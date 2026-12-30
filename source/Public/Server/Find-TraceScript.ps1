function Find-TraceScript
{
    <#
    .SYNOPSIS
    Lists PowerShell scripts on connected servers.
    .DESCRIPTION
    Sends a discovery script over each open session. A successful scan replaces
    the server's Targets list, even when empty. An unavailable session reports a
    server-specific error. Keep the session open to read logs from these targets.
    .PARAMETER Server
    One or more connected servers. Accepts pipeline input.
    .PARAMETER Timeout
    Maximum seconds for all servers. Defaults to ten.
    .PARAMETER ThrottleLimit
    Maximum simultaneous scans. Defaults to 32.
    .INPUTS
    TraceServer. Accepts connected servers from the pipeline.
    .OUTPUTS
    TraceTarget. Each script includes Server, Id, UserName, Script and Path.
    .EXAMPLE
    $servers | Find-TraceScript | Select-Object Server, Id, Script, Path

    Scan the servers previously returned by Connect-TraceServer.
    .EXAMPLE
    $servers | Find-TraceScript | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5

    Read the last five lines of each matching remote transcript.
    .LINK
    Connect-TraceServer
    .LINK
    Get-TraceTarget
    .LINK
    Get-TraceLog
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [Alias('Servers')]
        [TraceServer[]]$Server,
        [ValidateRange(1, 3600)] [int]$Timeout = 10,
        [ValidateRange(1, 1024)] [int]$ThrottleLimit = 32
    )

    begin { $serversToScan = [Collections.Generic.List[TraceServer]]::new() }
    process { $serversToScan.AddRange($Server) }
    end {
        if (!$serversToScan.Count) { return }
        Invoke-TraceServerCommand -Server $serversToScan -Command ${function:Get-TraceHostInventory} `
            -Timeout $Timeout -ThrottleLimit $ThrottleLimit |
            ForEach-Object {
                $entry = $_.Server
                if ($_.Failure) {
                    Write-Error "Discovery failed on $($entry.Name): $($_.Failure)"
                } else {
                    $entry.Targets = @(
                        $_.Data[0].Targets | ConvertTo-TraceTarget -Server $entry.Name -Session $entry.Session
                    )
                    $entry.Targets
                }
            }
    }
}
