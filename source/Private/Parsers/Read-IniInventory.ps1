function Read-IniInventory {
    param($Path)
    $all = @{ children=@{} }
    $groups = @{ all=$all }
    $group = $all
    $section = 'hosts'
    $links = @{}
    foreach ($line in Get-Content -LiteralPath $Path) {
        $line = ($line -replace '(^|\s)[#;].*$', '').Trim()
        if (-not $line) { continue }
        if ($line -match '^\[([^:\]]+)(?::(vars|children))?\]$') {
            $name = $Matches[1]
            $section = $Matches[2] ?? 'hosts'
            if (-not $groups[$name]) { $groups[$name] = @{} }
            $group = $groups[$name]
        } elseif ($section -eq 'children') {
            if (-not $group.children) { $group.children = @{} }
            $group.children[$line] = $null
            $links[$line] = $true
        } elseif ($section -eq 'vars') {
            if ($line -notmatch '^([\w.-]+)\s*=\s*(.*)$') { throw 'Invalid group variable' }
            if (-not $group.vars) { $group.vars = @{} }
            $group.vars[$Matches[1]] = $Matches[2].Trim('"', "'")
        } else {
            $alias, $values = $line -split '\s+(?=[\w.-]+=)'
            if ($alias -match '\s') { throw 'Invalid INI host' }
            if (-not $group.hosts) { $group.hosts = @{} }
            $fields = @{}
            foreach ($pair in $values) {
                $key, $value = $pair -split '=', 2
                $fields[$key] = $value.Trim('"', "'")
            }
            $group.hosts[$alias] = $fields
        }
    }

    foreach ($name in $groups.Keys) {
        if ($name -ne 'all' -and -not $links[$name]) { $all.children[$name] = $groups[$name] }
        if (-not $groups[$name].children) { continue }
        foreach ($child in @($groups[$name].children.Keys)) {
            if (-not $groups[$child]) { throw "Unknown child group $child" }
            $groups[$name].children[$child] = $groups[$child]
        }
    }
    ConvertFrom-AnsibleGroup $all
}
