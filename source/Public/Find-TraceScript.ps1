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
    A server with a session opened by Connect-TraceServer.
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
    param([Parameter(Mandatory, ValueFromPipeline)] [TraceServer]$Server)

    process
    {
        if ($Server.Session.State -ne 'Opened')
        {
            Write-Error "$($Server.Name) has no open session. Run Connect-TraceServer first."
            return
        }

        try
        {
            $Server.Targets = @(
                Invoke-Command -Session $Server.Session -FilePath $script:DiscoveryScript -ErrorAction Stop |
                    ConvertTo-TraceTarget -Server $Server.Name -Session $Server.Session
            )
            $Server.Targets
        }
        catch
        {
            Write-Error "Discovery failed on $($Server.Name): $_"
        }
    }
}


function Find-TraceScriptsParallel
{
    param([Parameter(Mandatory, ValueFromPipeline)] [TraceServer]$Server)

    begin
    {
        $jobs = @()
    }

    process
    {
        if ($Server.Session.State -ne 'Opened')
        {
            Write-Error "$($Server.Name) has no open session. Run Connect-TraceServer first."
            return
        }

        $jobs += [pscustomobject]@{

            Server = $Server
            Job    = Invoke-Command -Session $Server.Session -FilePath $script:DiscoveryScript -AsJob
        }
    }
    # Jobs start in process, so all servers are already working when we wait here.
    end
    {
        if (-not $jobs) { return }
        $null = Wait-Job -Job $jobs.Job -Timeout 10

        foreach ($item in $jobs)
        {
            $entry = $item.Server
            if ($item.Job.State -eq 'Running')
            {
                Write-Error "$($entry.Name): discovery timed out"
                continue
            }

            try
            {
                $entry.Targets = @(
                    Receive-Job $item.Job -ErrorAction Stop |
                      ConvertTo-TraceTarget -Server $entry.Name -Session $entry.Session
                )
                $entry.Targets
            }
            catch { Write-Error "Discovery failed on $($entry.Name): $_" }
            finally { Remove-Job $item.Job -Force }
        }
    }

}
