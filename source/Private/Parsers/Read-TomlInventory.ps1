function Read-TomlInventory
{
    param($Path)

    $server = $null
    foreach ($line in Get-Content -LiteralPath $Path)
    {
        $line = $line.Trim()
        if (-not $line -or $line.StartsWith('#')) { continue }

        if ($line.StartsWith('[[servers]]'))
        {
            $tail = $line.Substring(11).Trim()
            if ($tail -and -not $tail.StartsWith('#')) { throw 'Invalid [[servers]] header' }
            if ($null -ne $server) { $server }
            $server = @{}
            continue
        }

        if ($null -eq $server) { throw 'Expected a [[servers]] header' }
        $pair = $line.Split('=', 2, 'TrimEntries')
        if ($pair.Length -ne 2 -or -not $pair[0]) { throw 'Expected a TOML key and value' }

        $key = $pair[0]
        $value = $pair[1]
        if ($server.ContainsKey($key)) { throw "Duplicate TOML key $key" }

        # A # inside a quoted path is part of the path.
        if ($value.StartsWith('"') -or $value.StartsWith("'"))
        {
            $quote = $value[0]
            $end = 1
            while ($end -lt $value.Length -and $value[$end] -ne $quote)
            {
                if ($quote -eq '"' -and $value[$end] -eq '\') { $end++ }
                $end++
            }
            if ($end -ge $value.Length) { throw "Unterminated string for $key" }
            $tail = $value.Substring($end + 1).Trim()
            if ($tail -and -not $tail.StartsWith('#')) { throw "Invalid value for $key" }

            if ($quote -eq "'")
            {
                $server[$key] = $value.Substring(1, $end - 1)
            }
            else
            {
                $server[$key] = ConvertFrom-Json -InputObject $value.Substring(0, $end + 1)
            }
            continue
        }

        $value = $value.Split('#', 2)[0].Trim()
        $number = 0
        if ($value -ceq 'true') { $server[$key] = $true }
        elseif ($value -ceq 'false') { $server[$key] = $false }
        elseif ([int]::TryParse($value, [ref]$number)) { $server[$key] = $number }
        else { throw "Expected a quoted string, integer or boolean for $key" }
    }

    if ($null -ne $server) { $server }
}
