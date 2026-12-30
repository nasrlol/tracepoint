function Disconnect-TraceTarget
{
    <#
    .SYNOPSIS
    Releases the current debugger attachment.
    .DESCRIPTION
    Closes the named pipe without stopping the script. Safe to call when
    detached. SSH sessions opened by Connect-TraceServer remain open.
    .INPUTS
    None.
    .OUTPUTS
    None.
    .EXAMPLE
    Disconnect-TraceTarget

    Leave the attached process running.
    .LINK
    Connect-TraceTarget
    .LINK
    Remove-PSSession
    #>
    $state = $script:TraceState
    if ($state.RemoteSession.State -eq 'Opened') {
        Invoke-Command -Session $state.RemoteSession -ErrorAction Continue -ScriptBlock {
            if ($global:TracePipe) { $global:TracePipe.Dispose() }
            $global:TracePipe = $null
        }
    }
    if ($state.Session) { $state.Session.Dispose() }
    $state.RemoteSession = $null
    $state.Session = $null
    $state.TargetId = 0
}
