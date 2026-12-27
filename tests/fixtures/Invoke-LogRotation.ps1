# Schrijft een applicatielog en roteert het boven een maximale grootte; houdt de laatste N archieven.
# Logt via Add-Content en Out-File (doelwit voor M2).
param(
    [int]$Iterations = 0,          # 0 = blijven lopen
    [double]$IntervalSeconds = 1,
    [int]$MaxKB = 4,
    [int]$Keep = 3
)
$ErrorActionPreference = 'Stop'
$Sandbox = if ($env:TRACE_SANDBOX) { $env:TRACE_SANDBOX } else { Join-Path $PSScriptRoot '../sandbox' }
$appDir = Join-Path $Sandbox 'app'
$appLog = Join-Path $appDir 'app.log'
$rotationLog = Join-Path $appDir 'rotation.log'
$null = New-Item -ItemType Directory -Force $appDir

$levels = 'INFO', 'INFO', 'INFO', 'WARN', 'ERROR'
for ($teller = 1; $Iterations -eq 0 -or $teller -le $Iterations; $teller++) {
    # Een paar regels "applicatie-uitvoer" per ronde.
    for ($request = 1; $request -le 20; $request++)
    {
        $time = Get-Date -Format o
        $level = Get-Random -InputObject $levels
        $duration = Get-Random -Maximum 500
        $line = "$time $level request=$teller.$request duur=${duration}ms"
        Add-Content -Path $appLog -Value $line
    }

    if ((Get-Item $appLog).Length -gt $MaxKB * 1KB) {
        # app.log.(Keep-1) -> app.log.Keep, ..., app.log -> app.log.1; alles boven Keep weg.
        Remove-Item "$appLog.$Keep" -ErrorAction Ignore
        for ($index = $Keep - 1; $index -ge 1; $index--) {
            if (Test-Path "$appLog.$index") { Move-Item "$appLog.$index" "$appLog.$($index + 1)" -Force }
        }
        Move-Item $appLog "$appLog.1" -Force
        "$(Get-Date -Format o) geroteerd in ronde $teller" | Out-File -FilePath $rotationLog -Append
    }
    Start-Sleep -Seconds $IntervalSeconds
}
