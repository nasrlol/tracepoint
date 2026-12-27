# Maakt telkens een zip van een datamap en houdt de laatste N back-ups.
# Doelwit voor tracepoints (M4): volg $teller en $size zonder het script te stoppen.
param(
    [int]$Iterations = 0,          # 0 = blijven lopen
    [double]$IntervalSeconds = 3,
    [ValidateRange(0, [int]::MaxValue)] [int]$Keep = 5
)
$ErrorActionPreference = 'Stop'
$Sandbox = if ($env:TRACE_SANDBOX) { $env:TRACE_SANDBOX } else { Join-Path $PSScriptRoot '../sandbox' }
$dataDir = Join-Path $Sandbox 'data'
$backupDir = Join-Path $Sandbox 'backup'
$null = New-Item -ItemType Directory -Force $dataDir, $backupDir

# Startdata als de map leeg is.
if (-not (Get-ChildItem $dataDir)) {
    for ($index = 1; $index -le 5; $index++)
    {
        $path = Join-Path $dataDir "doc$index.txt"
        Set-Content -Path $path -Value "document $index"
    }
}

for ($teller = 1; $Iterations -eq 0 -or $teller -le $Iterations; $teller++) {
    # De data verandert tussen twee back-ups.
    "wijziging $teller op $(Get-Date -Format o)" | Add-Content (Join-Path $dataDir 'changes.txt')

    $zip = Join-Path $backupDir "backup-$(Get-Date -Format 'yyyyMMdd-HHmmss-fff').zip"
    Compress-Archive -Path (Join-Path $dataDir '*') -DestinationPath $zip
    $size = (Get-Item $zip).Length
    "back-up $teller -> $(Split-Path $zip -Leaf) ($size bytes)"

    $files = Get-ChildItem $backupDir -Filter 'backup-*.zip'
    $backups = @($files | Sort-Object Name -Descending)
    for ($index = $Keep; $index -lt $backups.Count; $index++)
    {
        Remove-Item -LiteralPath $backups[$index].FullName
    }
    Start-Sleep -Seconds $IntervalSeconds
}
