#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }
# Gegeven: de fixtures draaien als losse pwsh -File-processen.
# Verwacht: Get-TraceTarget geeft elke fixture terug met het juiste pad,
#           en geen processen zonder scriptpad (interactieve shells) of de eigen sessie.

BeforeDiscovery {
    # Invoke-Crash stopt na een paar seconden vanzelf, dus die laten we hier weg.
    $script:fixtures = Get-ChildItem (Join-Path $PSScriptRoot '../fixtures') -Filter '*.ps1' |
        Where-Object BaseName -ne 'Invoke-Crash' |
        ForEach-Object { @{ Name = $_.BaseName; Path = $_.FullName } }
}

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../source/Trace.psd1') -Force

    # Eigen sandbox, zodat de test niet botst met fixtures die je zelf al draait.
    $script:oldSandbox = $env:TRACE_SANDBOX
    $env:TRACE_SANDBOX = Join-Path $TestDrive 'sandbox'

    $names = (Get-ChildItem (Join-Path $PSScriptRoot '../fixtures') -Filter '*.ps1' |
        Where-Object BaseName -ne 'Invoke-Crash').BaseName
    $null = & (Join-Path $PSScriptRoot '../Start-Fixtures.ps1') -Name $names
    $script:started = Get-Content (Join-Path $env:TRACE_SANDBOX 'pids.json') -Raw | ConvertFrom-Json

    # Een proces verschijnt pas in Get-PSHostProcessInfo als pwsh opgestart is: even wachten.
    $deadline = (Get-Date).AddSeconds(15)
    do {
        Start-Sleep -Milliseconds 500
        $script:targets = @(Get-TraceTarget)
        $missing = $started | Where-Object { $_.Id -notin $targets.Id }
    } while ($missing -and (Get-Date) -lt $deadline)
}

AfterAll {
    $null = & (Join-Path $PSScriptRoot '../Stop-Fixtures.ps1')
    $env:TRACE_SANDBOX = $script:oldSandbox
    Remove-Module Trace -ErrorAction Ignore
}

Describe 'Get-TraceTarget' {
    It 'vindt <Name> met het juiste pad' -TestCases $fixtures {
        $id = ($started | Where-Object Name -eq $Name).Id
        $target = $targets | Where-Object Id -eq $id

        $target | Should -Not -BeNullOrEmpty
        $target.Path | Should -Be $Path
        $target.Script | Should -Be $Name
    }

    It 'geeft geen processen zonder scriptpad terug' {
        $targets | Where-Object { -not $_.Path } | Should -BeNullOrEmpty
    }

    It 'geeft de eigen sessie niet terug' {
        $targets.Id | Should -Not -Contain $PID
    }
}
