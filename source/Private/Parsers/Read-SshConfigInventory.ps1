using namespace System.Collections.Generic

function Read-SshConfigInventory
{
    param($Path)

    $fields = @{
        HostName     = 'HostName'
        User         = 'UserName'
        Port         = 'Port'
        IdentityFile = 'KeyFilePath'
    }
    $patterns = @('*')
    $names = [ordered]@{}
    $rules = [List[object]]::new()

    # Collect rules first. A wildcard can apply to hosts declared later.
    foreach ($line in Get-Content -LiteralPath $Path)
    {
        $line = ($line -replace '\s+#.*$', '').Trim()
        if (-not $line -or $line.StartsWith('#')) { continue }

        $parts = $line.Split([char[]]" `t=", 2)
        if ($parts.Length -lt 2) { continue }

        $key = $parts[0]
        $value = $parts[1].TrimStart(' ', "`t", '=').Trim('"')
        if ($key -eq 'Match' -or $key -eq 'Include')
        {
            throw "Unsupported SSH directive $key"
        }

        if ($key -eq 'Host')
        {
            $patterns = $value.Split([char[]]" `t", [StringSplitOptions]::RemoveEmptyEntries)
            foreach ($alias in $patterns)
            {
                if ($alias.IndexOfAny([char[]]'!*?') -lt 0)
                {
                    $names[$alias] = $true
                }
            }
        }
        elseif ($fields.ContainsKey($key))
        {
            $rules.Add(@{
                Patterns = $patterns
                Field = $fields[$key]
                Value = $value
            })
        }
    }

    foreach ($alias in $names.Keys)
    {
        $record = @{ Name = $alias }
        foreach ($rule in $rules)
        {
            # SSH keeps the first matching value for each field.
            if ($record.ContainsKey($rule.Field)) { continue }
            if (Test-SshHostPattern $alias $rule.Patterns)
            {
                $record[$rule.Field] = $rule.Value
            }
        }
        $record
    }
}

function Test-SshHostPattern
{
    param($Name, $Patterns)

    $matched = $false
    foreach ($pattern in $Patterns)
    {
        if ($pattern.StartsWith('!'))
        {
            if ($Name -like $pattern.Substring(1)) { return $false }
        }
        elseif ($Name -like $pattern)
        {
            $matched = $true
        }
    }
    return $matched
}
