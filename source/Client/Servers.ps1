function Close-ClientSessions($servers)
{
    foreach ($server in $servers) {
        if ($server.Session) { Remove-PSSession -Session $server.Session -ErrorAction Continue }
    }
}

function Invoke-ClientConnect($state, $path)
{
    if (!$path) { throw 'Usage: connect <path>' }

    $inventory = @(Import-TraceServer $path)
    $connected = @($inventory | Connect-TraceServer -ErrorAction SilentlyContinue)

    if ($state.CurrentServer) { Invoke-ClientDetach $state }
    Close-ClientSessions $state.Servers
    $state.Inventory = $inventory
    $state.Servers = $connected
    $connected | Format-Table Name, HostName, Port, UserName | Out-Host

    foreach ($server in $inventory) {
        if (!$server.Session) { $Host.UI.WriteLine("Not connected: $($server.Name)") }
    }
}

function Invoke-ClientTest($state, $name)
{
    if (!$state.Inventory) { throw 'Use connect <path> first.' }
    if ($name) {
        foreach ($server in $state.Inventory) {
            if ($server.Name -eq $name) {
                Test-TraceServer $server | Format-List | Out-Host
                return
            }
        }
        throw "Unknown server '$name'."
    }

    $state.Inventory | Test-TraceServer |
        Format-Table Server, Version, UserName, Subsystem, Debug, Ready, Reason -Wrap | Out-Host
}

function Invoke-ClientScan($state)
{
    if (!$state.Servers) { throw 'Not connected. Use connect <path> first.' }
    $state.Servers | Find-TraceScript -ErrorAction Continue |
        Format-Table Server, Id, UserName, Script, Path | Out-Host
}

function Invoke-ClientServers($path)
{
    if (!$path) { $path = "$PSScriptRoot/../../tests/fleet/server.yml" }
    Import-TraceServer $path | Format-Table Name, HostName, Port, UserName, Debug | Out-Host
}
