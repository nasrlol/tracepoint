function Read-YamlInventory {
    param($Path)

    Import-Module powershell-yaml -ErrorAction Stop
    $yaml = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Yaml -Ordered
    if (-not $yaml.all) { throw "Missing top-level all group" }
    ConvertFrom-AnsibleGroup $yaml.all
}
