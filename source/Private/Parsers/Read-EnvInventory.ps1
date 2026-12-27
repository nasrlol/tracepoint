function Read-EnvInventory
{
    param($Path)

    $records = [ordered]@{}
    $fields = 'Name', 'HostName', 'Port', 'UserName', 'KeyFilePath', 'Debug'

    foreach ($line in Get-Content -LiteralPath $Path)
    {
        $line = $line.Trim()
        if ($line.StartsWith('export '))
        {
            $line = $line.Substring(7).TrimStart()
        }

        $parts = $line.Split('=', 2, 'TrimEntries')
        if ($parts.Length -ne 2) { continue }

        # NAME describes a single server. SERVER_2_NAME belongs to server 2.
        $id = 'server'
        $field = $parts[0]
        if ($field -like 'SERVER_*')
        {
            $key = $field.Split('_', 3)
            if ($key.Length -ne 3 -or $key[1] -notmatch '^[0-9]+$') { continue }
            $id = 'server' + $key[1]
            $field = $key[2]
        }

        if ($field -notin $fields) { continue }
        if (-not $records.Contains($id))
        {
            $records[$id] = @{}
        }
        $records[$id][$field] = $parts[1].Trim('"', "'")
    }
    return $records.Values
}
