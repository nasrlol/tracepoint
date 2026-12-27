function Get-TraceCallStack
{
    <#
    .SYNOPSIS
    Reads a snapshot of the attached local script's call stack.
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

    $session = $script:TraceState.Session
    if ($null -eq $session -or $session.RunspaceStateInfo.State -ne 'Opened')
    {
        throw 'Attach to a running script first.'
    }

    $command = [powershell]::Create()
    try
    {
        $command.Runspace = $session
        $path = Join-Path $PSScriptRoot '../Remote/Get-CallStack.ps1'
        $null = $command.AddScript([IO.File]::ReadAllText($path))
        $frames = $command.Invoke()
        if ($command.HadErrors) { throw $command.Streams.Error[0] }
        return $frames
    }
    finally
    {
        $command.Dispose()
    }
}
