#!/usr/bin/env pwsh
# Een ingang voor lokaal, CI en Emacs.
#
#   ./build.ps1               lint
#   ./build.ps1 test          unit, fuzz, mutation
#   ./build.ps1 all           lint + test
#   ./build.ps1 lint          PSScriptAnalyzer op source/, tests/, run.ps1 en build.ps1
#
# Fixtures starten en stoppen: gebruik start en stop in ./run.ps1
[CmdletBinding()]
param(
    [ValidateSet('all', 'lint', 'test')]
    [string[]]$Task = 'lint'
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if ('all' -in $Task -or 'lint' -in $Task)
{
    Write-Output '== lint'
    # Existing Emacs sessions can have the Nix bundle path without its PSModulePath entry.
    $analyzer = if ($env:PSES_BUNDLE_PATH) {
        Join-Path $env:PSES_BUNDLE_PATH 'PSScriptAnalyzer'
    } else {
        'PSScriptAnalyzer'
    }
    Import-Module $analyzer
    $severity = 'Warning', 'Error', 'ParseError'
    # Emacs creates .# lock files while a buffer has unsaved changes.
    $scripts = @{
        File = $true
        Recurse = $true
        Force = $true
        Include = '*.ps1', '*.psm1', '*.psd1'
        Exclude = '.#*'
    }
    $findings = @(
        Get-ChildItem -Path source @scripts | Invoke-ScriptAnalyzer -Severity $severity
        Get-Item build.ps1, run.ps1 | Invoke-ScriptAnalyzer -Severity $severity
        # Fixtures: variabelen die alleen bestaan om ze vanuit de debugger te bekijken, ziet de analyzer als ongebruikt.
        Get-ChildItem -Path tests @scripts |
            Invoke-ScriptAnalyzer -Severity $severity -ExcludeRule PSUseDeclaredVarsMoreThanAssignments
    )
    if ($findings.Count -gt 0)
    {
        # path:line:col: severity: message, so Emacs compilation-mode can jump to it.
        $findings | ForEach-Object {
            $kind = if ($_.Severity -eq 'Warning') { 'warning' } else { 'error' }
            '{0}:{1}:{2}: {3}: {4} [{5}]' -f $_.ScriptPath, ($_.Line ?? 1), ($_.Column ?? 1), $kind, $_.Message, $_.RuleName
        }
        Write-Error "lint: $($findings.Count) bevinding(en)" -ErrorAction Continue
        exit 1
    }
    'lint: 0 bevinding(en)'
    'alles geslaagd: lint'
}

if ('all' -in $Task -or 'test' -in $Task)
{
    Import-Module Pester -MinimumVersion 5.0
    foreach ($suite in 'unit', 'fuzz')
    {
        Write-Output "== $suite"
        $result = Invoke-Pester -Path "$PSScriptRoot/tests/$suite" -PassThru
        if ($result.Result -ne 'Passed' -or $result.PassedCount -eq 0)
        {
            throw "$suite tests failed or no tests ran"
        }
    }
    Write-Output '== mutation'
    & "$PSScriptRoot/tests/mutation/Invoke-MutationTests.ps1"
}
