function Disconnect-TraceTarget
{
    <#
    .SYNOPSIS
    Releases the current local debugger attachment.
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
    if ($state.Session)
    {
        $state.Session.Dispose()
        $state.Session = $null
        $state.TargetId = 0
    }
}
