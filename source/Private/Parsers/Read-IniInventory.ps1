function Read-IniInventory
{
    param($Path)

    $all = @{ children = @{} }
    $groups = @{ all = $all }
    $group = $all
    $section = 'hosts'
    $childNames = @{}

    foreach ($line in Get-Content -LiteralPath $Path)
    {
        $line = ($line -replace '(^|\s)[#;].*$', '').Trim()
        if (-not $line) { continue }

        # [web], [web:vars] or [web:children]
        if ($line.StartsWith('[') -and $line.EndsWith(']'))
        {
            $header = $line.Substring(1, $line.Length - 2).Split(':')
            $name = $header[0]
            $section = 'hosts'
            if ($header.Length -gt 1) { $section = $header[1] }
            if (-not $name -or $header.Length -gt 2 -or $section -notin 'hosts','vars','children')
            {
                throw "Invalid group header $line"
            }

            if (-not $groups.ContainsKey($name)) { $groups[$name] = @{} }
            $group = $groups[$name]
            continue
        }

        if (-not $group.ContainsKey($section)) { $group[$section] = @{} }

        if ($section -eq 'children')
        {
            $group.children[$line] = $null
            $childNames[$line] = $true
        }
        elseif ($section -eq 'vars')
        {
            $pair = $line.Split('=', 2, 'TrimEntries')
            if ($pair.Length -ne 2 -or -not $pair[0]) { throw 'Invalid group variable' }
            $group.vars[$pair[0]] = $pair[1].Trim('"', "'")
        }
        else
        {
            # Split only before another key=value so values can contain spaces.
            $parts = $line -split '\s+(?=[\w.-]+=)'
            $alias = $parts[0]
            if ($alias -match '\s') { throw 'Invalid INI host' }

            $fields = @{}
            for ($index = 1; $index -lt $parts.Length; $index++)
            {
                $pair = $parts[$index].Split('=', 2)
                $fields[$pair[0]] = $pair[1].Trim('"', "'")
            }
            $group.hosts[$alias] = $fields
        }
    }

    # Resolve references after reading the file so groups can appear in any order.
    foreach ($name in $groups.Keys)
    {
        $group = $groups[$name]
        if ($name -ne 'all' -and -not $childNames.ContainsKey($name))
        {
            $all.children[$name] = $group
        }

        if (-not $group.children) { continue }
        $children = @($group.children.Keys)
        foreach ($child in $children)
        {
            if (-not $groups.ContainsKey($child)) { throw "Unknown child group $child" }
            $group.children[$child] = $groups[$child]
        }
    }

    ConvertFrom-AnsibleGroup $all
}
