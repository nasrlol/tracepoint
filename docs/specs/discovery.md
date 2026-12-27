# Script discovery

- Given a local PowerShell script launched with `pwsh -File`, `Get-TraceTarget` returns its PID, process name, script name, path and user. It skips its own process and hosts without a script path.
- Given an open session from `Connect-TraceServer`, `Find-TraceScript` runs the same discovery script in that session. The remote host only needs PowerShell. It returns plain records. The client creates `TraceTarget` objects and sets `Server` to the inventory name.
- A successful scan replaces the server's `Targets` list, including when there are no matches. The session remains available to the caller.
- A missing or closed session reports the server name and skips that server. A failed scan must never fall back to local discovery.

The integration tests use a separate PowerShell process for remoting. They exercise script transfer and serialization without requiring an SSH server.
