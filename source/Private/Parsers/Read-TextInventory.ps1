function Read-TextInventory {
    param($Path)
    foreach ($line in Get-Content -LiteralPath $Path) {
        $name = ($line -split '#', 2)[0].Trim()
        if ($name) { @{ Name = $name } }
    }
}
