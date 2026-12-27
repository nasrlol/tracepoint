function Read-Psd1Inventory
{
    param($Path)

    $inventory = Import-PowerShellDataFile -LiteralPath $Path
    return $inventory.Servers
}
