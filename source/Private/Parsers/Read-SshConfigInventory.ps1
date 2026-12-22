function Read-SshConfigInventory {
    param($Path)
    $fields = @{ HostName='HostName'; User='UserName'; Port='Port'; IdentityFile='KeyFilePath' }
    $patterns = @('*')
    $names = [ordered]@{}
    $rules = foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -notmatch '^\s*(\w+)(?:\s*=\s*|\s+)(.+?)\s*$') { continue }
        $key = $Matches[1]
        $value = ($Matches[2] -replace '\s+#.*$', '').Trim('"')
        if ($key -in 'Match','Include') { throw "Unsupported SSH directive $key" }
        if ($key -eq 'Host') {
            $patterns = $value -split '\s+'
            foreach ($alias in $patterns) {
                if ($alias -notmatch '[!*?]') { $names[$alias] = $true }
            }
        } elseif ($fields[$key]) {
            @{ Patterns=$patterns; Field=$fields[$key]; Value=$value }
        }
    }

    # SSH uses the first matching setting, including defaults from Host *.
    foreach ($alias in $names.Keys) {
        $record = @{ Name=$alias }
        foreach ($rule in $rules) {
            if ($record.ContainsKey($rule.Field)) { continue }
            $applies = $false
            foreach ($pattern in $rule.Patterns) {
                if ($alias -like $pattern.TrimStart('!')) {
                    if ($pattern.StartsWith('!')) { $applies = $false; break }
                    $applies = $true
                }
            }
            if ($applies) { $record[$rule.Field] = $rule.Value }
        }
        $record
    }
}
