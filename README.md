# Trace

## Install and run Trace

- **Linux** — Install [Nix](https://nixos.org/download/).
- **Windows with WSL** — Install [WSL](https://learn.microsoft.com/en-us/windows/wsl/install), then install [Nix](https://nixos.org/download/) inside WSL.

From the project folder in Linux or WSL, run

```sh
nix-shell
./run.ps1
```

Nix installs PowerShell and the required modules automatically.

**Native Windows** — With PowerShell 7.4 or later installed, run this from the project folder. The `servers` example below also needs the `powershell-yaml` module.

```powershell
pwsh -NoProfile -File .\run.ps1
```

## Try Trace

Enter these commands at the `trace:` prompt.

```text
servers
start Watch-DiskSpace
list
logs Watch-DiskSpace 5
stop
q
```

Type `help` for all commands or `help logs` for a usage example. Use `start` to launch all fixtures. Quitting stops the fixtures started here. The `attach` and `bt` commands are experimental.

`servers <path>` previews an inventory. The prompt lists and reads scripts on the local machine. Use the PowerShell commands below for remote discovery.

The [client](source/Trace.Client.ps1) runs the interactive prompt. In a regular PowerShell session you can use the [library](source/Trace.Library.psm1) directly.

```powershell
Import-Module ./source/Trace.psd1
Get-Command -Module Trace
Get-Help Get-TraceLog -Full
Get-TraceTarget | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5
```

Pipe a target from `Find-TraceScript` into `Get-TraceLog` to read over its existing SSH session. Automatic discovery looks for `Start-Transcript` in a trusted script on disk. Use `-Path` with an absolute log filename when the path is dynamic or the target has a different environment. See [log retrieval](docs/specs/logs.md).

## Tests and CI

Run `./build.ps1 test` from the development shell for the CI suites. Use `./build.ps1 integration` to test local processes, named pipes and remoting without an SSH server. The default `./build.ps1` runs lint. Use `./build.ps1 all` for every check.

The unit tests run first. A seeded fuzz test then generates valid and malformed inventory ports. Finally, the mutation tests change port bounds and boolean parsing in temporary copies of the module. Each change must cause its designated unit test to fail.

Branch pushes to Valencia run [`.ci.sh`](.ci.sh) in an offline sandbox. With GitHub as `origin` and Valencia as a second remote, `git push valencia HEAD` sends the current branch to Valencia. Check `fal ci status`, `fal ci logs` or [the CI dashboard](https://ci.nsrddyn.com).

The sandbox needs the prebuilt `trace-ci` command on its `PATH`. Build [ci.nix](ci.nix) outside the sandbox on a Nix host matching the runner's platform. Refresh the runner's package whenever the pinned dependencies change. The runner needs the complete Nix store closure, including PowerShell and the modules.

To run the same package locally without the full development shell, use

```sh
nix-build ci.nix
./result/bin/trace-ci
```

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
