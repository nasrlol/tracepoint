function Watch-TraceCrash
{
    <#
    .SYNOPSIS
    Installs or removes an independent error watcher.
    .DESCRIPTION
    Omit Target to use the current attachment. Explicit targets use temporary
    pipes. Detaching does not remove a watcher. Caught errors can also fire it.
    .PARAMETER Target
    Local or remote PID or unique running script name.
    .PARAMETER Server
    Connected server with debugging enabled. Requires Target.
    .PARAMETER Remove
    Remove only the Trace crash watcher.
    .EXAMPLE
    Watch-TraceCrash -Target Invoke-Crash
    .EXAMPLE
    Watch-TraceCrash -Server $server -Target 944 -Remove
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Position=0)][ValidateNotNullOrEmpty()][string]$Target,
        [ValidateNotNull()][TraceServer]$Server,
        [switch]$Remove
    )

    $remote = $null
    if ($Server) {
        if (!$Target) { throw 'Specify a target on the server.' }
        if (!$Server.Debug) { throw "Debugging disabled on $($Server.Name)." }
        $remote = $Server.Session
        if ($remote.State -ne 'Opened') { throw "Not connected to $($Server.Name)." }
    }

    $id = 0
    if (!$Target) {
        $id = $script:TraceState.TargetId
        $remote = $script:TraceState.RemoteSession
        if (!$id) { throw 'Attach first or specify a target.' }
    } elseif (![int]::TryParse($Target, [ref]$id)) {
        $id = (Resolve-TraceScript $Server $Target).Id
    }

    $machine = if ($Server) { $Server.Name } elseif ($remote) { $remote.ComputerName } else { 'local' }
    $operation = if ($Remove) { 'Remove crash watcher' } else { 'Install crash watcher' }
    if (!$PSCmdlet.ShouldProcess("${machine}:$id", $operation)) { return }

    $source = ${function:Set-TraceCrashWatcher}.ToString()
    $action = if (!$Remove) { ${function:Save-TraceSnapshot}.ToString() }
    $status = Invoke-TracePipeCommand $id $remote $source $action
    [pscustomobject]@{ Server = $machine; Id = $id; Watcher = $status }
}
