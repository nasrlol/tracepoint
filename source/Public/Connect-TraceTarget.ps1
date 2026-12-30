function Connect-TraceTarget
{
    <#
    .SYNOPSIS
    Attaches to a local or remote PowerShell script.
    .DESCRIPTION
    Keeps one attachment. A failed pipe open leaves the previous attachment intact.
    .PARAMETER Target
    Process ID or unique script or process name, with optional .ps1 extension.
    .PARAMETER Server
    Connected inventory server with debugging enabled. Omit for local scripts.
    .PARAMETER PassThru
    Return the attached process ID on success.
    .EXAMPLE
    Connect-TraceTarget Invoke-Mule
    .EXAMPLE
    Connect-TraceTarget -Server $server -Id 944
    #>
    param(
        [Parameter(Mandatory, Position=0)]
        [Alias('Id', 'Name')]
        [ArgumentCompleter({
            $prefix = $args[2]
            Get-TraceTarget | ForEach-Object { $_.Script, $_.ProcessName, [string]$_.Id } |
                Where-Object { $_ -like "$prefix*" } | Sort-Object -Unique
        })]
        [string]$Target,

        [ValidateNotNull()]
        [TraceServer]$Server,
        [switch]$PassThru
    )

    $state = $script:TraceState
    $remote = $null
    if ($Server) {
        if (-not $Server.Debug) { throw "Debugging disabled on $($Server.Name)." }
        $remote = $Server.Session
        if ($remote.State -ne 'Opened') { throw "Not connected to $($Server.Name)." }
    }

    $id = 0
    if (-not [int]::TryParse($Target, [ref]$id)) {
        $scriptTarget = Resolve-TraceScript $Server $Target
        $id = $scriptTarget.Id
    }

    # The pipe must be opened on the machine that owns the PID.
    $open = {
        param($id, $onServer)
        if ($id -lt 1 -or $id -eq $PID) { throw "Invalid target PID: $id" }
        if ($onServer -and $global:TracePipe.ConnectionInfo.ProcessId -eq $id -and
            $global:TracePipe.RunspaceStateInfo.State -eq 'Opened') { return }
        if (-not (Get-Process -Id $id -ErrorAction Ignore)) {
            if ($onServer) { throw "No remote process with PID $id." }
            throw "No local process with PID $id."
        }
        $pipe = [System.Management.Automation.Runspaces.NamedPipeConnectionInfo]::new($id)
        $pipe.OpenTimeout = 5000
        $session = [runspacefactory]::CreateRunspace($pipe)
        try { $session.Open() } catch { $session.Dispose(); throw }
        if (!$onServer) { return $session }

        # Keep the live runspace in this SSH session across commands.
        if ($global:TracePipe) { $global:TracePipe.Dispose() }
        $global:TracePipe = $session
    }

    if ($remote) {
        Invoke-Command -Session $remote -ScriptBlock $open -ArgumentList $id, $true -ErrorAction Stop
        if ($remote -ne $state.RemoteSession) { Disconnect-TraceTarget }
        $state.RemoteSession = $remote
    } elseif ($state.TargetId -ne $id -or $state.Session.RunspaceStateInfo.State -ne 'Opened') {
        $session = & $open $id $false
        Disconnect-TraceTarget
        $state.Session = $session
    }
    $state.TargetId = $id
    if ($PassThru) { return $id }
}
