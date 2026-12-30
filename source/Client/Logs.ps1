function Split-LogArguments([string]$text)
{
    $text = $text.Trim()
    if (!$text) { throw 'Usage: logs [server:]<pid|name> [tail]' }

    # Only the last word can be a line count. Keep spaces in script names.
    $space = $text.LastIndexOfAny([char[]]" `t")
    if ($space -lt 0) { return $text, 20 }

    $last = $text.Substring($space + 1)
    $count = 0
    if (![int]::TryParse($last, [ref]$count)) { return $text, 20 }
    if ($count -lt 1) { throw 'Line count must be positive.' }
    return $text.Substring(0, $space).TrimEnd(), $count
}

function Show-ClientLogs($rows)
{
    if (!$rows) { return }
    $files = @($rows | Group-Object -Property Path -CaseSensitive)
    foreach ($file in $files) {
        if ($files.Count -gt 1) { $Host.UI.WriteLine("==> $($file.Name) <==") }
        foreach ($row in $file.Group) {
            $Host.UI.WriteLine([string]$row.Line)
        }
    }
}

function Invoke-ClientLogs($state, $argument)
{
    $name, $tail = Split-LogArguments $argument
    if ($name -in 'here', 'this') {
        if (!$state.CurrentId) { throw 'Attach to a running script first.' }
        $name = $state.CurrentId
        $server = $state.CurrentServer
    } else {
        $address = Resolve-TraceTarget $state $name
        $name = $address.Target
        $server = $address.Server
    }

    try {
        $options = @{ Name = $name; Tail = $tail }
        if ($server) { $options.Server = $server }
        $rows = Get-TraceLog @options -ErrorAction Stop
    } catch {
        # The prompt has no -Path option.
        $message = $_.Exception.Message.Replace(' Supply the log file with -Path.', '')
        Write-Warning $message.Replace(' Select a log with -Path.', '')
        return
    }
    Show-ClientLogs $rows
}
