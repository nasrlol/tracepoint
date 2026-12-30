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

    # Let the fixture create its transcript before Pester snapshots TestDrive
    # for the first Describe block and cleans up files created inside it.
    $script:transcript = Join-Path $env:TRACE_SANDBOX 'logs/diskspace.log'
    $deadline = (Get-Date).AddSeconds(15)
    while (-not (Select-String -LiteralPath $transcript -Pattern 'vrij' -Quiet -ErrorAction Ignore)) {
        if ((Get-Date) -gt $deadline) { throw "No fixture output in $transcript" }
        Start-Sleep -Milliseconds 200
    }
}

AfterAll {
    $null = & (Join-Path $PSScriptRoot '../Stop-Fixtures.ps1')
    $env:TRACE_SANDBOX = $script:oldSandbox
    Remove-Module Trace -ErrorAction Ignore
}

Describe 'Get-TraceTarget' {
    It 'keeps spaces in the script path and excludes arguments after it' {
        $path = Join-Path $TestDrive 'worker with spaces.ps1'
        Set-Content -LiteralPath $path -Value 'Start-Sleep -Seconds 30'
        $info = [System.Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path)
        foreach ($arg in '-NoProfile', '-File', $path, 'extra') {
            $info.ArgumentList.Add($arg)
        }
        $worker = [System.Diagnostics.Process]::Start($info)
        try {
            $deadline = (Get-Date).AddSeconds(10)
            do {
                Start-Sleep -Milliseconds 100
                $target = Get-TraceTarget | Where-Object Id -eq $worker.Id
            } until ($target -or $worker.HasExited -or (Get-Date) -gt $deadline)
            $target.Path | Should -Be $path
            $target.Script | Should -Be 'worker with spaces'
        }
        finally {
            if (-not $worker.HasExited) { $worker.Kill() }
            $worker.Dispose()
        }
    }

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
    It 'can read a fixture by PID from the prompt after a usage error' {
        $client = Join-Path $PSScriptRoot '../../run.ps1'
        $commands = 'logs', "logs $($ids['Watch-DiskSpace']) 5", 'exit'
        $output = $commands | & (Get-Process -Id $PID).Path -NoProfile -File $client | Out-String
        $LASTEXITCODE | Should -Be 0
        $output | Should -Match 'Usage: logs'
        $output | Should -Match 'vrij'
    }

    It 'reads the running transcript without attaching to the script' {
        $target = $targets[$ids['Watch-DiskSpace']]
        $lines = @($target | Get-TraceLog -Tail 10)
        $lines.Count | Should -BeLessOrEqual 10
        $lines[-1].Path | Should -Be $transcript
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

Describe 'Local debugger connection' {
    AfterEach { Disconnect-TraceTarget }

    It 'offers each matching script name once during tab completion' {
        $line = 'Connect-TraceTarget -Target Invoke-Mu'
        $suggestions = (TabExpansion2 $line $line.Length).CompletionMatches
        @($suggestions | Where-Object CompletionText -eq 'Invoke-Mule').Count | Should -Be 1
        $suggestions.CompletionText | Should -Not -Contain 'Watch-DiskSpace'
    }

    It 'attaches silently, reads the script stack and leaves the target running' {
        $id = $ids['Invoke-Mule']
        $output = @(Connect-TraceTarget -Id $id)
        $output | Should -BeNullOrEmpty
        $frames = @(Get-TraceCallStack -Id $id)
        $frames.ScriptName | Should -Contain $targets[$id].Path
        Disconnect-TraceTarget
        { Get-TraceCallStack } | Should -Throw '*Attach*first*'
        (Get-Process -Id $id).HasExited | Should -BeFalse
    }
}

Describe 'Server checks over remoting' {
    It 'checks a clean session alongside an offline host without changing the session' {
        $runspace = [runspacefactory]::CreateOutOfProcessRunspace($null)
        try {
            $runspace.Open()
            Set-Content "$TestDrive/check.txt" -Value 'offline','vm01'
            $offline, $server = Import-TraceServer "$TestDrive/check.txt"
            $server.Session = [System.Management.Automation.Runspaces.PSSession]::Create($runspace, 'test', $null)
            $rows = @(Test-TraceServer -Server @($offline, $server))
            $rows.Server | Should -Be @('offline','vm01')
            $rows[1].Subsystem | Should -BeTrue
            $rows[1].VersionOK | Should -BeTrue
            $rows[1].Reason | Should -Match 'disabled'
            $rows[1].AccessibleIds | Should -Contain $ids['Invoke-Mule']
            $server.Debug = $true
            Invoke-Command -Session $server.Session -ScriptBlock { function global:Get-PSHostProcessInfo {} }
            $result = Test-TraceServer $server
            $result.Ready | Should -BeFalse
            $result.Reason | Should -Match 'pipe'
            $server.Session.State | Should -Be Opened
        } finally {
            $runspace.Dispose()
        }
    }
}
