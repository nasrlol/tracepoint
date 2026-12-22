function Read-Psd1Inventory {
    param($Path)
    (Import-PowerShellDataFile -LiteralPath $Path).Servers
}
