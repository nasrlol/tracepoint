function New-TraceServerCheck($server, $probe, $failure)
{
    $issues = @()
    if ($failure) {
        $issues += $failure
    } elseif (!$probe) {
        $issues += 'No response from the PowerShell session.'
    } else {
        if (!$probe.VersionOK) { $issues += 'PowerShell 7.4 or newer required.' }
        if ($probe.DeniedIds) { $issues += "Check process ownership for PID $($probe.DeniedIds -join ', ')." }
        if ($probe.HiddenPipeIds) { $issues += "No visible PSHost pipe for PID $($probe.HiddenPipeIds -join ', '). Check temporary directory isolation." }
        if (!$probe.AccessibleIds -and !$probe.DeniedIds -and !$probe.HiddenPipeIds) {
            $issues += 'No running pwsh -File scripts to check.'
        }
    }
    if (!$server.Debug) { $issues += 'Debugging disabled in inventory.' }

    [pscustomobject]@{
        Server        = $server.Name
        Subsystem     = $server.Session.State -eq 'Opened'
        Version       = $probe.Version
        VersionOK     = $probe.VersionOK
        UserName      = $probe.UserName
        Debug         = $server.Debug
        AccessibleIds = $probe.AccessibleIds
        DeniedIds     = $probe.DeniedIds
        HiddenPipeIds = $probe.HiddenPipeIds
        Ready         = $issues.Count -eq 0
        Reason        = $issues -join ' '
    }
}
