function ConvertTo-TraceServer($row, [string]$file, [string]$directory, [string]$format)
{
    $name = $row.Name ?? $row.HostName
    $hostname = $row.HostName ?? $row.Name

    if (-not $name -or -not $hostname -or $name -match '\s' -or $hostname -match '\s')
    {
        throw "${file}: missing or invalid server name"
    }
    $server = [TraceServer]::new()
    $server.Name = $name
    $server.HostName = $hostname
    $server.UserName = $row.UserName

    if ($null -ne $row.Port)
    {
        $port = [string]$row.Port
        foreach ($digit in $port.ToCharArray()) {
            if (![char]::IsAsciiDigit($digit)) { throw "${file}: invalid port for $name" }
        }
        $number = 0
        if ($port.Length -gt 5 -or ![int]::TryParse($port, [ref]$number) -or
            $number -lt 1 -or $number -gt 65535) {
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

    return $server
}
