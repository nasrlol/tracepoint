function Connect-TraceServer
{
    <#
    .SYNOPSIS
    Opens a PowerShell SSH session for each inventory server.
    .DESCRIPTION
    Reuses an open session. A new connection uses the server's SSH settings and
    a five-second connection timeout. A failure reports the server name and
    skips that server unless you use -ErrorAction Stop. Close sessions when done.
    .PARAMETER Server
    A server returned by Import-TraceServer. The host must support PowerShell
    remoting over SSH. Configure host trust and authentication before connecting.
    .INPUTS
    TraceServer. Pipe one or more inventory entries to this command.
    .OUTPUTS
    TraceServer. Each successful server has an open Session property.
    .EXAMPLE
    $servers = @(Import-TraceServer ./tests/fleet/server.yml | Connect-TraceServer)
    try {
        $servers | Find-TraceScript
    }
    finally {
        $servers | ForEach-Object { Remove-PSSession -Session $_.Session }
    }

    Discover scripts on the running test fleet and release the connections.
    .LINK
    Import-TraceServer
    .LINK
    Find-TraceScript
    #>
    [CmdletBinding()]
    [OutputType([TraceServer])]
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
                Write-Error "$($Server.Name) ($($Server.HostName):$($Server.Port)): connection failed: $_"
                return
            }
        }

        $Server
    }
}
