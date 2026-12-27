#!/usr/bin/env pwsh

<#
.SYNOPSIS
Checks Trace with PSScriptAnalyzer and Pester.
.DESCRIPTION
Run from the Nix development shell. Integration tests start local PowerShell
processes and use named pipes. They need no SSH server or virtual machine.
.PARAMETER Task
lint (default) checks scripts. test runs the CI unit, fuzz and mutation suites.
integration exercises live processes. all runs every check.
.EXAMPLE
./build.ps1 test

Run the same suites as CI.
.EXAMPLE
./build.ps1 all

Run lint and all tests, including integration.
#>
[CmdletBinding()]
param(
    [ValidateSet('all', 'lint', 'test', 'integration')]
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

if ('all' -in $Task -or 'test' -in $Task -or 'integration' -in $Task)
{
    Import-Module Pester -MinimumVersion 5.0
}

function Invoke-TraceTestSuite([string]$Suite)
{
    Write-Output "== $Suite"
    $result = Invoke-Pester -Path "$PSScriptRoot/tests/$Suite" -PassThru
    if ($result.Result -ne 'Passed' -or $result.PassedCount -eq 0)
    {
        throw "$Suite tests failed or no tests ran"
    }
}

if ('all' -in $Task -or 'test' -in $Task)
{
    Invoke-TraceTestSuite unit
    Invoke-TraceTestSuite fuzz
    Write-Output '== mutation'
    & "$PSScriptRoot/tests/mutation/Invoke-MutationTests.ps1"
}

if ('all' -in $Task -or 'integration' -in $Task)
{
    Invoke-TraceTestSuite integration
}
