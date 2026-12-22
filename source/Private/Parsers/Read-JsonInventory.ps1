function Read-JsonInventory {
    param($Path)
    $data = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    if ($data.servers) { return $data.servers }
    $data
}
