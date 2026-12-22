function Read-EnvInventory {
    param($Path)
    $records = [ordered]@{}
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*(?:export\s+)?(?:SERVER_(\d+)_)?(NAME|HOSTNAME|PORT|USERNAME|KEYFILEPATH|DEBUG)\s*=\s*(.*)$') {
            $id = 'server' + $Matches[1]
            if (-not $records.Contains($id)) { $records[$id] = @{} }
            $records[$id][$Matches[2]] = $Matches[3].Trim().Trim('"', "'")
        }
    }
    $records.Values
}
