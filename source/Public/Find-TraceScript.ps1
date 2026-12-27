function Find-TraceScript
{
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
