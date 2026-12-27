function Import-TraceServer
{
    param(
        [Parameter(Mandatory)] [string]$Path,
        [ValidateSet('Yaml','Ini','SSHConfig','Json','Csv','Psd1','Hcl','Toml','Xml','Text','Env')]
        [string]$Format = (Get-FileFormat $Path)
    )

    $ErrorActionPreference = 'Stop'
    $file = (Resolve-Path -LiteralPath $Path).ProviderPath
    $directory = Split-Path $file
    if ($Format -eq 'SSHConfig')
    {
        $directory = $HOME
    }

    switch ($Format)
    {
        'Yaml'      { $rows = Read-YamlInventory $file }
        'Ini'       { $rows = Read-IniInventory $file }
        'SSHConfig' { $rows = Read-SshConfigInventory $file }
        'Json'      { $rows = Read-JsonInventory $file }
        'Csv'       { $rows = Read-CsvInventory $file }
        'Psd1'      { $rows = Read-Psd1Inventory $file }
        'Hcl'       { $rows = Read-HclInventory $file }
        'Toml'      { $rows = Read-TomlInventory $file }
        'Xml'       { $rows = Read-XmlInventory $file }
        'Text'      { $rows = Read-TextInventory $file }
        'Env'       { $rows = Read-EnvInventory $file }
    }

    if (-not $rows)
    {
        throw "${file}: empty inventory"
    }

    # Check the whole file before we pipe anything into Connect-TraceServer.
    $servers = [ordered]@{}
    foreach ($row in $rows)
    {
        $name = $row.Name
        $hostname = $row.HostName
        if ($null -eq $name) { $name = $hostname }
        if ($null -eq $hostname) { $hostname = $name }

        if (-not $name -or -not $hostname -or $name -match '\s' -or $hostname -match '\s')
        {
            throw "${file}: missing or invalid server name"
        }
        if ($servers.Contains([string]$name))
        {
            throw "${file}: duplicate server $name"
        }

        $server = [TraceServer]::new()
        $server.Name = $name
        $server.HostName = $hostname
        $server.UserName = $row.UserName

        if ($null -ne $row.Port)
        {
            $port = [string]$row.Port
            if ($port.Length -eq 0 -or $port.Length -gt 5)
            {
                throw "${file}: invalid port for $name"
            }

            foreach ($character in $port.ToCharArray())
            {
                if ($character -lt '0' -or $character -gt '9')
                {
                    throw "${file}: invalid port for $name"
                }
            }

            $number = [int]$port
            if ($number -lt 1 -or $number -gt 65535)
            {
                throw "${file}: invalid port for $name"
            }
            $server.Port = $number
        }

        if ($null -ne $row.Debug)
        {
            # Text formats store false as a string. A direct bool cast would give true.
            if ($Format -in 'Csv','Ini','Env','Xml')
            {
                $server.Debug = [bool]::Parse($row.Debug)
            }
            elseif ($row.Debug -is [bool])
            {
                $server.Debug = $row.Debug
            }
            else
            {
                throw "${file}: invalid Debug for $name"
            }
        }

        $key = $row.KeyFilePath
        if ($key)
        {
            if ($key.StartsWith('~/'))
            {
                $key = Join-Path $HOME $key.Substring(2)
            }
            $server.KeyFilePath = [IO.Path]::GetFullPath($key, $directory)
        }

        $servers[$server.Name] = $server
    }

    return $servers.Values
}
