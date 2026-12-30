function Get-TraceCrash
{
    <#
    .SYNOPSIS
    Reads error snapshots saved by Trace watchers.
    .DESCRIPTION
    Reads the current account's saved reports, newest first. An error can be
    caught by the application, so a snapshot alone does not prove process exit.
    .PARAMETER Server
    Connected inventory server. Omit for local reports.
    .PARAMETER Id
    Filter by process ID.
    .EXAMPLE
    Get-TraceCrash -Server $server -Id 944
    #>
    [CmdletBinding()]
    param([ValidateNotNull()][TraceServer]$Server, [int]$Id)

    $read = {
        param($id)
        $directory = [IO.Path]::Combine($HOME, '.local', 'state', 'trace', 'crashes')
        if (![IO.Directory]::Exists($directory)) { return }
        $filter = if ($id) { "$id-*.json" } else { '*.json' }
        foreach ($file in Get-ChildItem -LiteralPath $directory -Filter $filter -File) {
            if ($file.LinkType) { continue }
            [IO.File]::ReadAllText($file.FullName)
        }
    }

    $serverName = if ($Server) { $Server.Name } else { [Environment]::MachineName }
    $json = if ($Server) {
        if ($Server.Session.State -ne 'Opened') { throw "Not connected to $serverName." }
        Invoke-Command -Session $Server.Session -ScriptBlock $read -ArgumentList $Id -ErrorAction Stop
    } else {
        & $read $Id
    }
    $reports = foreach ($item in $json) {
        $report = ConvertFrom-Json -InputObject $item
        $report | Add-Member -NotePropertyName Server -NotePropertyValue $serverName -PassThru
    }
    $reports | Sort-Object Time -Descending
}
