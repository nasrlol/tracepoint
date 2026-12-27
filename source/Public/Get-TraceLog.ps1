function Get-TraceLog
{
    <#
    .SYNOPSIS
    Reads the last lines of a text file or a running script's transcript.
    .DESCRIPTION
    Supply a target, an absolute path, or both. Without a path, Trace inspects
    the trusted script on disk for a single top-level Start-Transcript command.
    It never executes script expressions. For dynamic paths or a different
    runtime environment, specify the log explicitly.
    .PARAMETER Target
    A local or remote script from Get-TraceTarget or Find-TraceScript. Remote
    reads reuse the discovery session and fail if it has closed.
    .PARAMETER Path
    Absolute literal path on the target host, or on this computer when Target
    is omitted. Overrides transcript discovery. Wildcards are treated literally.
    .PARAMETER Tail
    Maximum number of lines per file, in file order. Defaults to 20. Must be positive.
    .INPUTS
    TraceTarget. Pipe one or more discovered scripts to this command.
    .OUTPUTS
    PSCustomObject. One object per line with Server, Id, Script, Path and Line.
    .EXAMPLE
    Get-TraceTarget | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5

    Read the last five transcript lines from each matching script.
    .EXAMPLE
    Get-TraceLog -Path /var/log/example.log | Select-Object -ExpandProperty Line

    Print just the text from a local log.
    .EXAMPLE
    $target | Get-TraceLog -Path /var/log/worker.log -Tail 1

    Read a known path on a target previously returned by Find-TraceScript.
    .LINK
    Get-TraceTarget
    .LINK
    Find-TraceScript
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)] [TraceTarget]$Target,
        [ValidateNotNullOrEmpty()] [string]$Path,
        [ValidateRange(1, [int]::MaxValue)] [int]$Tail = 20
    )

    process
    {
        $reader = Join-Path $PSScriptRoot '../Remote/Get-Log.ps1'
        $server = if ($Target) { $Target.Server } else { [Environment]::MachineName }
        try
        {
            if ($Target.Session)
            {
                if ($Target.Session.State -ne 'Opened') { throw 'The discovery session is closed.' }
                $rows = Invoke-Command -Session $Target.Session -FilePath $reader `
                    -ArgumentList $Target.Path, $Path, $Tail -ErrorAction Stop
            }
            else
            {
                $rows = & $reader -ScriptPath $Target.Path -Path $Path -Tail $Tail
            }
        }
        catch
        {
            Write-Error "Cannot read log on $server ($($Target.Script)): $_"
            return
        }

        foreach ($row in $rows)
        {
            [pscustomobject]@{
                Server = $server
                Id     = $Target.Id
                Script = $Target.Script
                Path   = $row.Path
                Line   = $row.Line
            }
        }
    }
}
