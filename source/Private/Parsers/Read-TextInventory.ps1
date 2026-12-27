function Read-TextInventory
{
    param($Path)

    foreach ($line in Get-Content -LiteralPath $Path)
    {
        $parts = $line.Split('#', 2)
        $name = $parts[0].Trim()
        if ($name) { @{ Name = $name } }
    }
}
