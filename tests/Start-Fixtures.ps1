[CmdletBinding()]
param(
    [string[]]$Name = '*'
)
$ErrorActionPreference = 'Stop'
$Sandbox = if ($env:TRACE_SANDBOX) { $env:TRACE_SANDBOX } else { Join-Path $PSScriptRoot 'sandbox' }
$outDir = Join-Path $Sandbox 'out'
$pidFile = Join-Path $Sandbox 'pids.json'
$null = New-Item -ItemType Directory -Force $outDir

if (Test-Path $pidFile) {
    throw "$pidFile bestaat al: draaien de fixtures nog? Gebruik eerst 'stop' in Trace."
}

$pwsh = (Get-Process -Id $PID).Path
$scripts = Get-ChildItem "$PSScriptRoot/fixtures" -Filter '*.ps1'
$started = [System.Collections.Generic.List[object]]::new()

foreach ($script in $scripts)
{
    $selected = $false
    foreach ($pattern in $Name)
    {
        if ($script.BaseName -like $pattern)
        {
            $selected = $true
            break
        }
    }
    if (-not $selected) { continue }

    $process = Start-Process -FilePath $pwsh -PassThru `
        -ArgumentList '-NoLogo', '-NoProfile', '-NonInteractive', '-File', $script.FullName `
        -RedirectStandardOutput (Join-Path $outDir "$($script.BaseName).out") `
        -RedirectStandardError (Join-Path $outDir "$($script.BaseName).err")

    $started.Add([pscustomobject]@{
        Name = $script.BaseName
        Id   = $process.Id
        Path = $script.FullName
    })
}

$json = ConvertTo-Json -InputObject $started
Set-Content -Path $pidFile -Value $json
$started | Format-Table -AutoSize | Out-String
"uitvoer per fixture in $outDir"
