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
./run.ps1                  # connect ./tests/fleet/fleet.yml, then scan
./tests/fleet/down.sh
```

The first start downloads about 400 MB. Each VM uses up to 1.5 GB of memory.

## Use it from PowerShell

```powershell
Import-Module ./source/Trace.psd1
$servers = Import-TraceServer ./tests/fleet/fleet.yml | Connect-TraceServer
$servers | Find-TraceScript | Where-Object Script -eq 'Watch-DiskSpace' | Get-TraceLog -Tail 5
$servers | ForEach-Object { Remove-PSSession $_.Session }
```

`Get-Command -Module Trace` lists the commands, `Get-Help <command> -Full` explains them.

## Test

```sh
./build.ps1        # lint
./build.ps1 all    # lint and all tests
```

## Docs

- [Architecture, tests and CI](docs/architectuur.md)
- [Inventory formats](docs/specs/inventory.md), [discovery](docs/specs/discovery.md), [logs](docs/specs/logs.md)
