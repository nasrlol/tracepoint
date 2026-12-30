using namespace Microsoft.PowerShell
using module ./Trace.psd1

foreach ($file in Get-ChildItem "$PSScriptRoot/Client" -Filter '*.ps1' -File) {
    . $file.FullName
}

class TraceClientState
{
    [TraceServer] $CurrentServer
    [int] $CurrentId
    [TraceServer[]] $Inventory = @()
    [TraceServer[]] $Servers = @()
    [bool] $StartedFixtures
}

function Read-TraceInput
{
    if ([Console]::IsInputRedirected) { return [Console]::ReadLine() }

    $Host.UI.Write('trace: ')
    return [PSConsoleReadLine]::ReadLine([runspace]::DefaultRunspace, $ExecutionContext, $true)
}

# Resolve the server once. Keep the PID or name intact so attach can open a PID directly.
function Resolve-TraceTarget($state, [string]$text)
{
    $parts = $text.Split(':')
    if ($parts.Count -gt 2 -or '' -in $parts) {
        throw "Invalid target '$text'. Use [server:]<pid|name>."
    }
    if ($parts.Count -eq 1) { return @{ Target = $text } }

    $server = Resolve-ClientServer $state $parts[0]
    return @{ Server = $server; Target = $parts[1] }
}

function Resolve-ClientServer($state, $name)
{
    foreach ($server in $state.Servers) {
        if ($server.Name -eq $name) { return $server }
    }
    throw "Not connected to $name."
}

function Invoke-ClientAttach($state, $argument)
{
    if (!$argument) { throw 'Usage: attach [server:]<pid|name>' }
    $target = Resolve-TraceTarget $state $argument
    $id = Connect-TraceTarget @target -PassThru
    $state.CurrentServer = $target.Server
    $state.CurrentId = $id
}

function Invoke-ClientDetach($state)
{
    Disconnect-TraceTarget
    $state.CurrentServer = $null
    $state.CurrentId = 0
}

function Invoke-ClientWatch($state, [string]$argument, [switch]$Remove)
{
    $kind, $targets = $argument.Split(' ', 2, 'TrimEntries')
    if ($kind -ne 'crash') { throw 'Usage: watch crash [server:pid,server:pid,...]' }
    if (!$targets) {
        if (!$state.CurrentId) { throw 'Attach first or specify a target.' }
        $targets = [string]$state.CurrentId
        if ($state.CurrentServer) { $targets = "$($state.CurrentServer.Name):$targets" }
    }

    foreach ($name in $targets.Split(',', 'TrimEntries')) {
        try {
            $target = Resolve-TraceTarget $state $name
            $result = Watch-TraceCrash @target -Remove:$Remove -ErrorAction Stop
            $Host.UI.WriteLine("$($result.Server):$($result.Id) - $($result.Watcher)")
        } catch {
            Write-Warning "${name}: $($_.Exception.Message)"
        }
    }
}

function Show-ClientCrashes($state, [string]$argument)
{
    $name, $id = $argument.Split(' ', 2, 'TrimEntries')
    $options = @{}
    if ($name) {
        $options.Server = Resolve-ClientServer $state $name
    }
    if ($id) { $options.Id = [int]$id }
    $reports = Get-TraceCrash @options
    if (!$reports) { $Host.UI.WriteLine('No error snapshots found.'); return }
    $reports | Format-List Server, Id, Time, Script, Line, ErrorType, Variables, CallStack | Out-Host
}

function Invoke-ClientBacktrace($state, $argument)
{
    if (!$argument) {
        Get-TraceCallStack | Out-Host
        return
    }
    $id = 0
    if (![int]::TryParse($argument, [ref]$id) -or $id -lt 1) { throw 'Usage: bt [pid]' }
    Invoke-ClientAttach $state $id
    Get-TraceCallStack | Out-Host
}

function Enter-TraceRepl
{
    $ErrorActionPreference = 'Stop'
    $state = [TraceClientState]::new()
    if (![Console]::IsInputRedirected) {
        Import-Module PSReadLine
        Set-Alias attach Connect-TraceTarget
        Set-PSReadLineKeyHandler -Key Tab -Function TabCompleteNext
    }

    Show-TraceHelp
    try {
        while ($true) {
            $line = Read-TraceInput
            if ($null -eq $line) { return }
            $command, $argument = $line.Trim().Split(' ', 2, 'TrimEntries')
            if (!$command) { continue }

            try {
                switch ($command) {
                    'start'     { Start-ClientFixtures $state $argument }
                    'stop'      { Stop-ClientFixtures $state }
                    'clear'     { Clear-Host }
                    'list'      { Get-TraceTarget | Format-Table Id, Script, Path | Out-Host }
                    'logs'      { Invoke-ClientLogs $state $argument }
                    'servers'   { Invoke-ClientServers $argument }
                    'connect'   { Invoke-ClientConnect $state $argument }
                    'test'      { Invoke-ClientTest $state $argument }
                    'scan'      { Invoke-ClientScan $state }
                    'attach'    { Invoke-ClientAttach $state $argument }
                    'watch'     { Invoke-ClientWatch $state $argument }
                    'unwatch'   { Invoke-ClientWatch $state $argument -Remove }
                    'crashes'   { Show-ClientCrashes $state $argument }
                    'detach'    { Invoke-ClientDetach $state }
                    'bt'        { Invoke-ClientBacktrace $state $argument }
                    'backtrace' { Invoke-ClientBacktrace $state $argument }
                    'help'      { Show-TraceHelp $argument }
                    'q'         { return }
                    'exit'      { return }
                    'quit'      { return }
                    default     { $Host.UI.WriteLine("Unknown command '$command'. Type help.") }
                }
            } catch {
                Write-Warning $_.Exception.Message
            }
        }
    } finally {
        Invoke-ClientDetach $state
        Close-ClientSessions $state.Servers
        if ($state.StartedFixtures) { & "$PSScriptRoot/../tests/Stop-Fixtures.ps1" }
    }
}

if ($MyInvocation.InvocationName -ne '.') { Enter-TraceRepl }
