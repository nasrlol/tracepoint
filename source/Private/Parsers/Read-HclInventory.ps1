function Read-HclInventory {
    param($Path)
    # Static server blocks only. Never evaluate Terraform expressions.
    $text = Get-Content -LiteralPath $Path -Raw
    $text = $text -replace '(?m)^\s*(#|//).*$', ''
    while ($text.Trim()) {
        if ($text -notmatch '(?s)^\s*server\s+"([^"]+)"\s*\{([^{}]*)\}') {
            throw 'Expected a static HCL server block'
        }
        $record = @{ Name = $Matches[1] }
        $body = $Matches[2]
        $text = $text.Substring($Matches[0].Length)
        foreach ($line in $body -split '\r?\n') {
            if (-not $line.Trim()) { continue }
            if ($line -notmatch '^\s*(\w+)\s*=\s*("(?:[^"\\]|\\.)*"|\d+|true|false)\s*(?:#.*|//.*)?$') {
                throw 'Expected one literal HCL assignment per line'
            }
            $record[$Matches[1]] = ConvertFrom-Json -InputObject $Matches[2]
        }
        $record
    }
}
