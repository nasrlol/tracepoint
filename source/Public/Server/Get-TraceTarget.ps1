function Get-TraceTarget
{
    <#
    .SYNOPSIS
    Lists local PowerShell processes running a script with -File.
    .DESCRIPTION
    Reports scripts visible to the current user. Skips this process, interactive
    shells and processes that exit during discovery. Use Find-TraceScript for
    remote servers. Discovery does not attach a debugger.
    .INPUTS
    None.
    .OUTPUTS
    TraceTarget. Each target includes Server, Id, UserName, ProcessName, Script and Path.
    .EXAMPLE
    Get-TraceTarget | Format-Table Id, UserName, Script, Path

    Identify a process by its script name and path.
    .EXAMPLE
    Get-TraceTarget | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5

    Read the latest lines from each matching local transcript.
    .LINK
    Find-TraceScript
    .LINK
    Connect-TraceTarget
    .LINK
    Get-TraceLog
    #>
    [CmdletBinding()]
    param()

    (Get-TraceHostInventory).Targets | ConvertTo-TraceTarget -Server ([Environment]::MachineName)
}
