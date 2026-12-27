function Read-JsonInventory
{
    param($Path)

    $json = Get-Content -LiteralPath $Path -Raw
    $data = ConvertFrom-Json -InputObject $json
    if ($data.servers) { return $data.servers }
    return $data
}
