#!/usr/bin/env pwsh
# Een ingang voor lokaal, CI en Emacs.
#
#   ./build.ps1               alles: lint
#   ./build.ps1 lint          PSScriptAnalyzer op source/, tests/ en build.ps1
#
# Scripts om aan te attachen: ./tests/Start-Fixtures.ps1 en ./tests/Stop-Fixtures.ps1
[CmdletBinding()]
param(
    [ValidateSet('all', 'lint')]
    [string[]]$Task = 'all'
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$Task = $Task | ForEach-Object {
    switch ($_) {
        'all' { 'lint' }
        default { $_ }
    }
} | Select-Object -Unique

function Invoke-Lint {
    # PSScriptAnalyzer zit in PowerShell Editor Services (shell.nix); anders uit de Gallery.
    if ($env:PSES_BUNDLE_PATH) { Import-Module (Join-Path $env:PSES_BUNDLE_PATH 'PSScriptAnalyzer') }
    else { Import-Module PSScriptAnalyzer }
    $severity = 'Warning', 'Error', 'ParseError'
    $findings = @(
        Invoke-ScriptAnalyzer -Path source -Recurse -Severity $severity
        Invoke-ScriptAnalyzer -Path build.ps1 -Severity $severity
        # Fixtures: variabelen die alleen bestaan om ze vanuit de debugger te bekijken, ziet de analyzer als ongebruikt.
        Invoke-ScriptAnalyzer -Path tests -Recurse -Severity $severity -ExcludeRule PSUseDeclaredVarsMoreThanAssignments
    )
    if ($findings) {
        $findings | Format-Table RuleName, Severity, ScriptName, Line, Message -AutoSize -Wrap | Out-String | Write-Output
    }
    "lint: $(@($findings).Count) bevinding(en)"
    @($findings).Count -eq 0
}

# Elke taak geeft eerst zijn uitvoer en als laatste $true of $false.
$failed = [System.Collections.Generic.List[string]]::new()
foreach ($t in $Task) {
    "== $t"
    $out = switch ($t) {
        'lint' { Invoke-Lint }
    }
    $out | Select-Object -SkipLast 1
    if (-not ($out | Select-Object -Last 1)) { $failed.Add($t) }
}

if ($failed) {
    Write-Error "mislukt: $($failed -join ', ')" -ErrorAction Continue
    exit 1
}
"alles geslaagd: $($Task -join ', ')"
