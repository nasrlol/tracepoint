function Read-YamlInventory
{
    param($Path)

    Import-Module powershell-yaml -ErrorAction Stop
    $text = Get-Content -LiteralPath $Path -Raw
    $yaml = ConvertFrom-Yaml -Yaml $text -Ordered
    if (-not $yaml.all) { throw "Missing top-level all group" }
    ConvertFrom-AnsibleGroup $yaml.all
}
