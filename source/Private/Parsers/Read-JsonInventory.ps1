function Read-JsonInventory
{
    param($Path)

    $json = Get-Content -LiteralPath $Path -Raw
    $data = ConvertFrom-Json -InputObject $json -NoEnumerate
    # Checking $data.servers on an array enumerates its members and can
    # produce a truthy array of nulls. Only unwrap an actual root property.
    if ($data.PSObject.Properties['servers']) { return $data.servers }
    return $data
}
