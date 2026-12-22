#!/usr/bin/env pwsh
Import-Module "$PSScriptRoot/source/Trace.psd1" -Force -ErrorAction Stop

function Start-TraceRepl
{
    $ErrorActionPreference = 'Stop'
    $started = $false
    $help = @'
start [script]   Start test fixtures
list             List running scripts
stop             Stop test fixtures
servers [path]   Read an inventory (default tests/fleet/server.yml)
attach <pid>     Attach to a script (experimental)
bt <pid>         Show its call stack (experimental)
help             Show commands
q or exit        Quit
'@

    Write-Host $help
    try
    {
        while ($true)
        {
            if ([Console]::IsInputRedirected)
            {
                $line = [Console]::ReadLine()
                if ($null -eq $line) { return }
            }
            else
            {
                $line = Read-Host 'trace'
            }
            $cmd, $arg = $line.Trim() -split '\s+', 2
            if (-not $cmd) { continue }

            try
            {
                switch ($cmd)
                {
                    'start' {
                        if (-not $arg) { $arg = '*' }
                        & "$PSScriptRoot/tests/Start-Fixtures.ps1" -Name $arg
                        $started = $true
                    }
                    'stop' {
                        & "$PSScriptRoot/tests/Stop-Fixtures.ps1"
                        $started = $false
                    }
                    'list' { Get-TraceTarget | Out-Host }
                    'servers' {
                        if (-not $arg) { $arg = "$PSScriptRoot/tests/fleet/server.yml" }
                        Import-TraceServer $arg | Format-Table Name, HostName, Port, UserName, Debug | Out-Host
                    }
                    { $_ -in 'attach','bt','backtrace' } {
                        if ($arg -notmatch '^[1-9]\d*$') { throw "Usage: $cmd <pid>" }
                        if ($cmd -eq 'attach') { Connect-TraceTarget -Id $arg | Out-Host }
                        else { Get-TraceCallStack -Id $arg | Out-Host }
                    }
                    'help' { Write-Host $help }
                    'q'    { return }
                    'exit' { return }
                    default { Write-Host "Unknown command '$cmd'. Type help." }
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
        if ($started) { & "$PSScriptRoot/tests/Stop-Fixtures.ps1" }
    }
}

Start-TraceRepl
