# Trace

Find, follow and debug PowerShell scripts running on your servers, over SSH. A server only needs PowerShell 7.4+ with the SSH `powershell` subsystem.

## Start

On Linux or WSL, install [Nix](https://nixos.org/download/), then run this from the project folder.

```sh
nix-shell
./run.ps1
```

On native Windows, run `pwsh -NoProfile -File .\run.ps1`. YAML inventories need the `powershell-yaml` module.

Enter these commands at the `trace:` prompt. Type `help` for the rest.

```text
start Watch-DiskSpace
list
logs Watch-DiskSpace 5
q
```

## Try it on test VMs

```sh
./tests/fleet/up.sh 4 1    # 4 running VMs, 1 offline server
cat tests/fleet/cache/known_hosts >> ~/.ssh/known_hosts    # only once
./run.ps1                  # connect ./tests/fleet/fleet.yml, then test and scan
./tests/fleet/down.sh
```

The first start downloads about 400 MB. Each VM uses up to 1.5 GB of memory.

## Use it from PowerShell

```powershell
Import-Module ./source/Trace.psd1
$servers = Import-TraceServer ./tests/fleet/fleet.yml | Connect-TraceServer
$servers | Test-TraceServer
$servers | Find-TraceScript | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5
$servers | ForEach-Object { Remove-PSSession $_.Session }
```

`Get-Command -Module Trace` lists the commands, `Get-Help <command> -Full` explains them.

Both `Test-TraceServer` and `Find-TraceScript` accept a single server, an
array or pipeline input. Use `-ThrottleLimit` to change the default of 32
concurrent requests and `-Timeout` to change the shared ten-second deadline.
The earlier parallel command names remain available as aliases.

## Check servers

After connecting, run `test` for the whole inventory or `test vm02` for details.
The check uses existing sessions and reports PowerShell version, debug policy,
script ownership and visible process pipes. It does not attach. An offline
entry or a server with no visible scripts gets a reason in the output.

## Watch several scripts for errors

After connecting, use names or PIDs from the scan. Each targeted server must
have `trace_debug: true`. The client opens one temporary pipe at a time.
Watchers keep running independently after detach or client exit.

```text
watch crash vm01:Invoke-Mule,vm02:Backup-Folder
crashes vm01
unwatch crash vm01:Invoke-Mule,vm02:Backup-Folder
```

With a script attached, `watch crash` and `unwatch crash` target that process.
Use `crashes` for local reports or `crashes vm01 944` to filter by server and PID.
Each process keeps up to eight error snapshots under
`~/.local/state/trace/crashes` on its host. Caught errors can also trigger
snapshots. Reports contain script paths, stack frames and numeric or boolean
variables. Treat them as sensitive. Restarted processes need a new watcher.

## Test

```sh
./build.ps1        # lint
./build.ps1 all    # lint and all tests
```

## Docs

- [Architecture, tests and CI](docs/architectuur.md)
- [Inventory formats](docs/specs/inventory.md), [discovery](docs/specs/discovery.md), [logs](docs/specs/logs.md)
