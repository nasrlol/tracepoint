# Trace

Run `./run.ps1` from the development shell to open the test REPL.

```text
servers
start Watch-DiskSpace
list
logs Watch-DiskSpace 5
stop
q
```

Use `start` for all fixtures, `servers <path>` for another inventory and `help` for the full command list. Quitting stops fixtures started by the REPL. The `attach` and `bt` commands are experimental.

The [client](source/Trace.Client.ps1) runs the interactive prompt. In a regular PowerShell session you can use the [library](source/Trace.Library.psm1) directly.

```powershell
Import-Module ./source/Trace.psd1
Get-TraceTarget | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5
```

Pipe a target from `Find-TraceScript` into `Get-TraceLog` to read over its existing SSH session. Automatic discovery looks for `Start-Transcript` in a trusted script on disk. Use `-Path` with an absolute log filename when the path is dynamic or the target has a different environment. See [log retrieval](docs/specs/logs.md).

## Discover running scripts

`Get-TraceTarget` lists local scripts. For SSH discovery, use a [server inventory](docs/specs/inventory.md) and hosts with the PowerShell SSH subsystem configured.

```powershell
Import-Module ./source/Trace.psd1
$servers = @(Import-TraceServer ./tests/fleet/server.yml | Connect-TraceServer)
try {
    $servers | Find-TraceScript | Format-Table Server, Id, UserName, Script, Path
}
finally {
    $servers | ForEach-Object { Remove-PSSession -Session $_.Session }
}
```

The example assumes the test VM is running and its SSH host key is trusted. You can scan again using the same sessions before closing them. Each successful scan refreshes the server's `Targets` list.

Both commands run [Get-Targets.ps1](source/Remote/Get-Targets.ps1). For SSH, PowerShell sends that script with `Invoke-Command -FilePath`. The client keeps the inventory, classes and REPL. The server needs no Trace installation.
