# Look up a running script on exactly one host. Never fall back to a local PID.
function Resolve-TraceScript($server, [string]$name)
{
    if ($server) {
        $scripts = Find-TraceScript -Server $server -ErrorAction Stop
    } else {
        $scripts = Get-TraceTarget
    }

    $id = 0
    $byId = [int]::TryParse($name, [ref]$id)
    $found = foreach ($item in $scripts) {
        if ($byId) {
            if ($item.Id -eq $id) { return $item }
        } elseif ($name -in $item.Script, "$($item.Script).ps1", $item.ProcessName) {
            $item
        }
    }

    if (!$found) { throw "No running script named $name" }
    if ($found.Count -gt 1) {
        throw "Multiple matches for $name. Specify a PID: $($found.Id -join ', ')"
    }
    return $found
}
