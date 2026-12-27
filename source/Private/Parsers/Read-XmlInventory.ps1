function Read-XmlInventory
{
    param($Path)

    [xml]$xml = Get-Content -LiteralPath $Path -Raw
    foreach ($node in $xml.SelectNodes('/servers/server'))
    {
        $record = @{}
        foreach ($field in $node.Attributes)
        {
            $record[$field.Name] = $field.Value
        }
        foreach ($field in $node.SelectNodes('*'))
        {
            $record[$field.Name] = $field.InnerText
        }
        $record
    }
}
