function Get-FileFormat
{
    param($Path)

    $name = [IO.Path]::GetFileName($Path)
    if ($name -eq 'config' -or $name -eq 'ssh_config')
    {
        return 'SSHConfig'
    }

    $extension = [IO.Path]::GetExtension($Path)
    switch ($extension)
    {
        '.yaml'      { return 'Yaml' }
        '.yml'       { return 'Yaml' }
        '.ini'       { return 'Ini' }
        '.sshconfig' { return 'SSHConfig' }
        '.json'      { return 'Json' }
        '.csv'       { return 'Csv' }
        '.psd1'      { return 'Psd1' }
        '.tf'        { return 'Hcl' }
        '.hcl'       { return 'Hcl' }
        '.toml'      { return 'Toml' }
        '.xml'       { return 'Xml' }
        '.txt'       { return 'Text' }
        '.env'       { return 'Env' }
        default      { throw "Unknown inventory format for $name. Specify -Format." }
    }
}
