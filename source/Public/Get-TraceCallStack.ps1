function Get-TraceCallStack
{
    <#
    .SYNOPSIS
    Reads a snapshot of the attached script's call stack.
    .DESCRIPTION
    Inspects runspace 1 of the target process. This experimental command can
    return no frames when the runspace is idle. Attach first or supply a PID.
    .PARAMETER Id
    Local process ID. Attaches to this process before reading the stack and
    leaves it attached for later calls. Omit to use the current attachment.
    .INPUTS
    None.
    .OUTPUTS
    PSCustomObject. Each frame includes Command, ScriptName and ScriptLineNumber.
    .EXAMPLE
    Get-TraceCallStack

    Inspect the process previously selected with Connect-TraceTarget.
    .EXAMPLE
    Get-TraceCallStack -Id 1234 | Format-Table Command, ScriptName, ScriptLineNumber

    Replace 1234 with the PID of a local PowerShell script.
    .LINK
    Connect-TraceTarget
    .LINK
    Disconnect-TraceTarget
    #>
    param([int]$Id)

    if ($PSBoundParameters.ContainsKey('Id'))
    {
        Connect-TraceTarget -Id $Id
    }

    $state = $script:TraceState
    $source = ${function:Get-TraceHostStack}.ToString()
    Invoke-TracePipeCommand $state.TargetId $state.RemoteSession $source
}
