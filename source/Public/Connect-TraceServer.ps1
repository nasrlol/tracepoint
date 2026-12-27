function Connect-TraceServer
{
    param([Parameter(Mandatory, ValueFromPipeline)] [TraceServer]$Server)

    # PowerShell calls this block once per server.
    process
    {
        if (-not $Server.Session -or $Server.Session.State -ne 'Opened')
        {
            try
            {
                $options = @{}
                if ($Server.UserName) { $options.UserName = $Server.UserName }
                if ($Server.KeyFilePath) { $options.KeyFilePath = $Server.KeyFilePath }
                $Server.Session = New-PSSession -HostName $Server.HostName -Port $Server.Port `
                    @options -ConnectingTimeout 5000 -ErrorAction Stop
            }
            catch
            {
                Write-Error "$($Server.Name) ($($Server.HostName):$($Server.Port)): kan niet verbinden: $_"
                return
            }
        }

        $Server
    }
}
