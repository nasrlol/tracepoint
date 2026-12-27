function Read-CsvInventory
{
    param($Path)

    Import-Csv -LiteralPath $Path
}
