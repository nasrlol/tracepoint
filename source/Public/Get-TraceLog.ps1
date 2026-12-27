function Get-TraceLog
{
    <#
    .SYNOPSIS
    Reads the last lines of a text log or a discovered script's transcript.
    .DESCRIPTION
    Automatic discovery inspects the script on disk. Use -Path for dynamic paths
    or when the running process has a different environment. Remote targets
    reuse the session that discovered them.
    .EXAMPLE
    Get-TraceTarget | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5
    .EXAMPLE
    Get-TraceLog -Path /var/log/example.log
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
