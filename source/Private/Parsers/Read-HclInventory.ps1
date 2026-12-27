function Read-HclInventory
{
    param($Path)

    # Read static server blocks only. Never evaluate Terraform expressions.
    $text = Get-Content -LiteralPath $Path -Raw
    $text = $text -replace '(?m)^\s*(#|//).*$', ''

    while ($text.Trim())
    {
        $open = $text.IndexOf('{')
        $close = $text.IndexOf('}')
        if ($open -lt 0 -or $close -lt $open)
        {
            throw 'Expected a static HCL server block'
        }

        $header = $text.Substring(0, $open).Trim()
        if ($header -notmatch '^server\s+"([^"]+)"$')
        {
            throw 'Expected a static HCL server block'
        }
        $record = @{ Name = $Matches[1] }
        $body = $text.Substring($open + 1, $close - $open - 1)
        $text = $text.Substring($close + 1)

        foreach ($line in $body.Split("`n"))
        {
            if (-not $line.Trim()) { continue }

            $pair = $line.Split('=', 2, 'TrimEntries')
            if ($pair.Length -ne 2 -or $pair[0] -notmatch '^\w+$')
            {
                throw 'Expected one HCL assignment per line'
            }

            # Keep comment markers inside quoted strings.
            $field = $pair[0]
            $literal = $pair[1]
            if ($literal.StartsWith('"'))
            {
                $end = $literal.LastIndexOf('"')
                if ($end -eq 0) { throw 'Unterminated HCL string' }
                $comment = $literal.Substring($end + 1).Trim()
                if ($comment -and !$comment.StartsWith('#') -and !$comment.StartsWith('//'))
                {
                    throw 'Expected one literal HCL assignment per line'
                }
                $literal = $literal.Substring(0, $end + 1)
            }
            else
            {
                $literal = ($literal -split '#|//', 2)[0].Trim()
                if ($literal -notmatch '^[0-9]+$' -and $literal -notin 'true','false')
                {
                    throw 'Expected a number, boolean or quoted string'
                }
            }

            $record[$field] = ConvertFrom-Json -InputObject $literal
        }
        $record
    }
}
