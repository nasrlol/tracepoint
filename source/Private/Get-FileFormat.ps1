function Get-FileFormat {
    param($Path)
    $name = [IO.Path]::GetFileName($Path)
    if ($name -in 'config','ssh_config') { return 'SSHConfig' }
    $formats = @{
        '.yaml'='Yaml'; '.yml'='Yaml'; '.ini'='Ini'; '.sshconfig'='SSHConfig'
        '.json'='Json'; '.csv'='Csv'; '.psd1'='Psd1'; '.tf'='Hcl'; '.hcl'='Hcl'
        '.toml'='Toml'; '.xml'='Xml'; '.txt'='Text'; '.env'='Env'
    }
    $format = $formats[[IO.Path]::GetExtension($Path)]
    if (-not $format) { throw "Unknown inventory format for $name. Specify -Format." }
    $format
}
