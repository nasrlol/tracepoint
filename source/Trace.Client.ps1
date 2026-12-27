Import-Module "$PSScriptRoot/Trace.psd1" -Force -ErrorAction Stop

function Enter-TraceRepl
{
    $ErrorActionPreference = 'Stop'
    $tests = Join-Path $PSScriptRoot '../tests'
    $started = $false
    $servers = @() # connected servers, filled by connect
    # Each entry supplies the usage, summary and a runnable example for help.
    $commands = [ordered]@{
        start   = '[script]', 'Start one local test script or all fixtures.', 'start Watch-DiskSpace'
        list    = '', 'List local scripts and their process IDs.', 'list'
        logs    = '<pid|name> [tail]', 'Read a local transcript. The default is 20 lines.', 'logs Watch-DiskSpace 5'
        stop    = '', 'Detach and stop the test fixtures.', 'stop'
        clear   = '', 'Clear the screen.', 'clear'
        servers = '[path]', 'Preview an inventory without connecting. Defaults to tests/fleet/server.yml.', 'servers ./hosts.txt'
        connect = '<path>', 'Connect to the servers in an inventory (YAML, INI, SSH config, JSON, CSV, PSD1, HCL, TOML, XML, text or .env).', 'connect ./tests/fleet/server.yml'
        scan    = '', 'List scripts on the connected servers.', 'scan'
        attach  = '<pid|name>', 'Attach to a local script by PID or unique name (experimental).', 'attach Invoke-Mule'
        bt      = '[pid]', 'Show the attached stack or attach by PID. Alias: backtrace.', 'bt'
        detach  = '', 'Disconnect and leave the script running.', 'detach'
        help    = '[command]', 'Show commands or a usage example.', 'help logs'
        q       = '', 'Quit and clean up fixtures started here. Alias: exit.', 'q'
    }

    function Show-TraceHelp([string]$Topic)
    {
        if ($Topic -eq 'backtrace') { $Topic = 'bt' }
        if ($Topic -eq 'exit') { $Topic = 'q' }
        if ($Topic -and -not $commands.Contains($Topic)) {
            throw "Unknown command '$Topic'. Type help."
        }
        foreach ($name in $commands.Keys) {
            if ($Topic -and $Topic -ne $name) { continue }
            $syntax, $summary, $example = $commands[$name]
            $Host.UI.WriteLine(('{0,-26} {1}' -f "$name $syntax", $summary))
            if ($Topic) { $Host.UI.WriteLine("Example: $example") }
        }
    }

    $interactive = -not [Console]::IsInputRedirected
    if ($interactive)
    {
        Import-Module PSReadLine
        Set-Alias attach Connect-TraceTarget
        Set-PSReadLineKeyHandler -Key Tab -Function TabCompleteNext
    }

    Show-TraceHelp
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
                    'clear' { Clear-Host }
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
                    'connect' {
                        if (-not $argument) { throw 'Usage: connect <path>' }
                        # One unreachable server must not stop the others.
                        $all = @(Import-TraceServer $argument)
                        $new = @($all | Connect-TraceServer -ErrorAction SilentlyContinue)

                        foreach ($server in $servers) { Remove-PSSession $server.Session }
                        $servers = $new
                        $servers | Format-Table Name, HostName, Port, UserName | Out-Host
                        foreach ($server in $all) {
                            if (-not $server.Session) { $Host.UI.WriteLine("Not connected: $($server.Name)") }
                        }
                    }
                    'scan' {
                        if (-not $servers) { throw 'Not connected. Use connect <path> first.' }
                        $servers | Find-TraceScript -ErrorAction Continue |
                          Format-Table Server, Id, UserName, Script, Path | Out-Host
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
                    'help' { Show-TraceHelp $argument }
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
        foreach ($server in $servers) { Remove-PSSession $server.Session }
        if ($started) { & "$tests/Stop-Fixtures.ps1" }
    }
}

Enter-TraceRepl
