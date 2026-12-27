#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }
# Gegeven: de fixtures draaien als losse pwsh -File-processen.
# Verwacht: Get-TraceTarget geeft elke fixture terug met het juiste pad,
#           en geen processen zonder scriptpad (interactieve shells) of de eigen sessie.

BeforeDiscovery {
    # Invoke-Crash stopt na een paar seconden vanzelf, dus die laten we hier weg.
    $fixtures = [System.Collections.Generic.List[object]]::new()
    foreach ($file in Get-ChildItem "$PSScriptRoot/../fixtures" -Filter '*.ps1')
    {
        if ($file.BaseName -eq 'Invoke-Crash') { continue }
        $fixtures.Add(@{ Name = $file.BaseName; Path = $file.FullName })
    }
}

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../source/Trace.psd1') -Force

    # Eigen sandbox, zodat de test niet botst met fixtures die je zelf al draait.
    $script:oldSandbox = $env:TRACE_SANDBOX
    $env:TRACE_SANDBOX = Join-Path $TestDrive 'sandbox'

    $names = [System.Collections.Generic.List[string]]::new()
    foreach ($file in Get-ChildItem "$PSScriptRoot/../fixtures" -Filter '*.ps1')
    {
        if ($file.BaseName -ne 'Invoke-Crash') { $names.Add($file.BaseName) }
    }
    $null = & "$PSScriptRoot/../Start-Fixtures.ps1" -Name $names
    $json = Get-Content "$env:TRACE_SANDBOX/pids.json" -Raw
    $script:ids = @{}
    foreach ($entry in ConvertFrom-Json -InputObject $json)
    {
        $ids[$entry.Name] = [int]$entry.Id
    }

    # Wacht tot alle gestarte processen zichtbaar zijn.
    $deadline = (Get-Date).AddSeconds(15)
    do
    {
        Start-Sleep -Milliseconds 500
        $script:targets = @{}
        foreach ($target in Get-TraceTarget)
        {
            $targets[$target.Id] = $target
        }

        $missing = $false
        foreach ($id in $ids.Values)
        {
            if (-not $targets.ContainsKey($id))
            {
                $missing = $true
                break
            }
        }
    } while ($missing -and (Get-Date) -lt $deadline)
}

AfterAll {
    $null = & (Join-Path $PSScriptRoot '../Stop-Fixtures.ps1')
    $env:TRACE_SANDBOX = $script:oldSandbox
    Remove-Module Trace -ErrorAction Ignore
}

Describe 'Get-TraceTarget' {
    It 'vindt <Name> met het juiste pad' -TestCases $fixtures {
        $id = $ids[$Name]
        $target = $targets[$id]

        $target | Should -Not -BeNullOrEmpty
        $target.Path | Should -Be $Path
        $target.Script | Should -Be $Name
    }

    It 'geeft geen processen zonder scriptpad terug' {
        foreach ($target in $targets.Values)
        {
            $target.Path | Should -Not -BeNullOrEmpty
        }
    }

    It 'geeft de eigen sessie niet terug' {
        $targets.Keys | Should -Not -Contain $PID
    }
}

Describe 'Get-TraceLog' {
    It 'reads the running transcript without attaching to the script' {
        $file = Join-Path $env:TRACE_SANDBOX 'logs/diskspace.log'
        $deadline = (Get-Date).AddSeconds(15)
        while (-not (Select-String -LiteralPath $file -Pattern 'vrij' -Quiet -ErrorAction Ignore) -and
               (Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 200
        }
        $target = $targets[$ids['Watch-DiskSpace']]
        $lines = @($target | Get-TraceLog -Tail 10)
        $lines.Count | Should -BeLessOrEqual 10
        $lines[-1].Path | Should -Be $file
        $lines[-1].Id | Should -Be $target.Id
        $lines.Line -join ' ' | Should -Match 'vrij'
    }

    It 'uses the discovery session and never falls back to local files after disconnect' {
        $runspace = [runspacefactory]::CreateOutOfProcessRunspace($null)
        try {
            $runspace.Open()
            $session = [System.Management.Automation.Runspaces.PSSession]::Create($runspace, 'test', $null)
            Set-Content "$TestDrive/reader.txt" 'vm01'
            $server = Import-TraceServer "$TestDrive/reader.txt"
            $server.Session = $session
            $target = $server | Find-TraceScript | Where-Object Id -eq $ids['Watch-DiskSpace']
            $line = $target | Get-TraceLog -Tail 1
            $line.Server | Should -Be vm01
            $line.Path | Should -Be (Join-Path $env:TRACE_SANDBOX 'logs/diskspace.log')
            $runspace.Close()
            { $target | Get-TraceLog -ErrorAction Stop } | Should -Throw '*vm01*closed*'
        }
        finally {
            $runspace.Dispose()
        }
    }
}

Describe 'Find-TraceScript' {
    It 'runs discovery in a clean session and builds TraceTarget objects on the client' {
        $runspace = [runspacefactory]::CreateOutOfProcessRunspace($null)
        try {
            $runspace.Open()
            $session = [System.Management.Automation.Runspaces.PSSession]::Create($runspace, 'test', $null)
            Set-Content "$TestDrive/hosts.txt" "offline`nvm01"
            $offline, $server = Import-TraceServer "$TestDrive/hosts.txt"
            $server.Session = $session

            $connected = $server | Connect-TraceServer
            $found = @($offline, $connected | Find-TraceScript -ErrorAction SilentlyContinue -ErrorVariable failures)
            $failures[0].ToString() | Should -Match 'offline'
            $mule = $found | Where-Object Id -EQ $ids['Invoke-Mule']
            $mule.GetType().Name | Should -Be TraceTarget
            $mule.Server | Should -Be vm01
            $mule.UserName | Should -Not -BeNullOrEmpty
            $mule.Path | Should -Be $targets[$ids['Invoke-Mule']].Path
            $server.Targets.Count | Should -Be $found.Count
            $server.Session.State | Should -Be Opened

            # Simulate a later scan with no script hosts in the remote session.
            Invoke-Command -Session $session -ScriptBlock { function global:Get-PSHostProcessInfo {} }
            @($server | Find-TraceScript).Count | Should -Be 0
            $server.Targets.Count | Should -Be 0
        }
        finally {
            $runspace.Dispose()
        }
    }

    It 'reports an unconnected server without running discovery locally' {
        Set-Content "$TestDrive/closed.txt" 'vm01'
        $server = Import-TraceServer "$TestDrive/closed.txt"
        { $server | Find-TraceScript -ErrorAction Stop } | Should -Throw '*vm01*'
    }
}
