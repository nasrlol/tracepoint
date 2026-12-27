using namespace System.Collections.Generic
using namespace System.Management.Automation.Runspaces

function Connect-TraceTarget
{
    <#
    .SYNOPSIS
    Attaches to a local PowerShell process for experimental stack inspection.
    .DESCRIPTION
    Opens a named pipe to a process you have permission to inspect. Trace keeps
    one attachment at a time. Connecting to the same PID reuses the attachment.
    A failed connection leaves the previous attachment intact.
    .PARAMETER Target
    Positive local PID or unique script or process name. Script names may include
    the .ps1 extension. Use a PID from Get-TraceTarget if several scripts match.
    Id and Name are aliases for this parameter.
    .INPUTS
    None.
    .OUTPUTS
    None. The attachment is stored in this Trace session.
    .EXAMPLE
    Connect-TraceTarget -Name Invoke-Mule
    try { Get-TraceCallStack } finally { Disconnect-TraceTarget }

    Inspect a running local fixture and release the attachment.
    .EXAMPLE
    Connect-TraceTarget -Id 1234

    Attach by PID. Replace 1234 with the local process ID from Get-TraceTarget.
    .LINK
    Get-TraceTarget
    .LINK
    Get-TraceCallStack
    .LINK
    Disconnect-TraceTarget
    #>
    param(
        [Parameter(Mandatory, Position=0)]
        [Alias('Id', 'Name')]
        [ArgumentCompleter({
            $prefix = $args[2]
            $suggestions = [List[string]]::new()
            foreach ($process in Get-TraceTarget)
            {
                $choices = $process.Script, $process.ProcessName, [string]$process.Id
                foreach ($choice in $choices)
                {
                    if ($choice -like "$prefix*" -and $choice -notin $suggestions)
                    {
                        $suggestions.Add($choice)
                    }
                }
            }
            $suggestions.Sort()
            return $suggestions
        })]
        [string]$Target
    )

    $id = 0
    if (-not [int]::TryParse($Target, [ref]$id))
    {
        $ids = [List[int]]::new()
        foreach ($process in Get-TraceTarget)
        {
            $fileName = $process.Script + '.ps1'
            if ($Target -eq $process.Script -or
                $Target -eq $fileName -or
                $Target -eq $process.ProcessName)
            {
                $ids.Add($process.Id)
            }
        }

        if ($ids.Count -eq 0)
        {
            throw "No running script named $Target"
        }
        if ($ids.Count -gt 1)
        {
            throw "Multiple matches for $Target. Specify a PID: $($ids -join ', ')"
        }
        $id = $ids[0]
    }

    if ($id -lt 1 -or $id -eq $PID) { throw "Invalid target PID: $id" }
    $state = $script:TraceState
    if ($state.TargetId -eq $id -and $state.Session.RunspaceStateInfo.State -eq 'Opened')
    {
        return
    }

    $pipe = [NamedPipeConnectionInfo]::new($id)
    $pipe.OpenTimeout = 5000
    $session = [RunspaceFactory]::CreateRunspace($pipe)
    try
    {
        $session.Open()
    }
    catch
    {
        $session.Dispose()
        throw
    }

    # Keep the previous connection until the new one succeeds.
    Disconnect-TraceTarget
    $state.TargetId = $id
    $state.Session = $session
}
