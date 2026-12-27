Import-Module "$PSScriptRoot/Trace.psd1" -Force -ErrorAction Stop

function Enter-TraceRepl
{
    $ErrorActionPreference = 'Stop'
    $tests = Join-Path $PSScriptRoot '../tests'
    $started = $false
    $help = @'
start [script]   Start test fixtures
list             List running scripts
logs <pid|name> [tail]   Show recent transcript lines (default 20)
stop             Stop test fixtures
servers [path]   Read an inventory (default tests/fleet/server.yml)
attach <pid>     Attach to a script (experimental)
attach <name>    Attach by name (Tab to complete)
bt [pid]         Show the attached script's call stack
detach           Close the connection
help             Show commands
q or exit        Quit
'@

    $interactive = -not [Console]::IsInputRedirected
    if ($interactive)
    {
        Import-Module PSReadLine
        Set-Alias attach Connect-TraceTarget
        Set-PSReadLineKeyHandler -Key Tab -Function TabCompleteNext
    }

    $Host.UI.WriteLine($help)
    try
    {
        while ($true)
        {
            if (-not $interactive)
            {
                $line = [Console]::ReadLine()
            }
            else
            {
                $Host.UI.Write('trace: ')
                $line = [Microsoft.PowerShell.PSConsoleReadLine]::ReadLine([runspace]::DefaultRunspace, $ExecutionContext, $true)
            }
            if ($null -eq $line) { return }

            $parts = $line.Trim().Split(' ', 2, 'TrimEntries')
            $command = $parts[0]
            $argument = $parts[1]
            if (-not $command) { continue }
            if ($command -eq 'backtrace') { $command = 'bt' }

            try
            {
                switch ($command)
                {
                    'start' {
                        if (-not $argument) { $argument = '*' }
                        & "$tests/Start-Fixtures.ps1" -Name $argument
                        $started = $true
                    }
                    'stop' {
                        Disconnect-TraceTarget
                        & "$tests/Stop-Fixtures.ps1"
                        $started = $false
                    }
                    'list' { Get-TraceTarget | Format-Table Id, Script, Path | Out-Host }
                    'logs' {
                        if ($argument -notmatch '^(.+?)(?:\s+([0-9]+))?$') {
                            throw 'Usage: logs <pid|name> [tail]'
                        }
                        $name = $Matches[1]
                        $tail = if ($Matches[2]) { [int]$Matches[2] } else { 20 }
                        $targets = @(Get-TraceTarget | Where-Object {
                            [string]$_.Id -eq $name -or $_.Script -eq $name -or "$($_.Script).ps1" -eq $name
                        })
                        if (!$targets.Count) { throw "No running script named $name" }
                        if ($targets.Count -gt 1) { throw "Multiple matches for $name. Specify a PID." }
                        $targets | Get-TraceLog -Tail $tail | Select-Object -ExpandProperty Line | Out-Host
                    }
                    'servers' {
                        if (-not $argument) { $argument = "$tests/fleet/server.yml" }
                        Import-TraceServer $argument | Format-Table Name, HostName, Port, UserName, Debug | Out-Host
                    }
                    'attach' {
                        if (-not $argument) { throw 'Usage: attach <pid or name>' }
                        Connect-TraceTarget $argument
                    }
                    'detach' { Disconnect-TraceTarget }
                    'bt' {
                        if (-not $argument)
                        {
                            Get-TraceCallStack | Out-Host
                            continue
                        }
                        $id = 0
                        if (-not [int]::TryParse($argument, [ref]$id) -or $id -lt 1)
                        {
                            throw 'Usage: bt [pid]'
                        }
                        Get-TraceCallStack -Id $id | Out-Host
                    }
                    'help' { $Host.UI.WriteLine($help) }
                    'q'    { return }
                    'exit' { return }
                    default { $Host.UI.WriteLine("Unknown command '$command'. Type help.") }
                }
            }
            catch
            {
                Write-Warning $_.Exception.Message
            }
        }
    }
    finally
    {
        Disconnect-TraceTarget
        if ($started) { & "$tests/Stop-Fixtures.ps1" }
    }
}

Enter-TraceRepl
