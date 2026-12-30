# Script discovery

- Given a local PowerShell script launched with `pwsh -File`, `Get-TraceTarget` returns its PID, process name, script name, path and user. It skips its own process and hosts without a script path.
- Given an open session from `Connect-TraceServer`, `Find-TraceScript` runs the same discovery script in that session. The remote host only needs PowerShell. It returns plain records. The client creates `TraceTarget` objects and sets `Server` to the inventory name.
- A successful scan replaces the server's `Targets` list, including when there are no matches. The session remains available to the caller.
- A missing or closed session reports the server name and skips that server. A failed scan must never fall back to local discovery.

The integration tests use a separate PowerShell process for remoting. They exercise script transfer and serialization without requiring an SSH server.

## Server checks

- Test-TraceServer and Find-TraceScript each accept one server, an array
  or a pipeline. Use the same concurrent transport, with a default deadline
  of ten seconds and a default concurrency limit of 32. The older Parallel
  names are aliases. Checks return one result per input in inventory order.
  Discovery emits target objects for successful servers and named errors
  for failures. An empty successful scan clears that server's targets.
- Use only the supplied session. An open session proves the PowerShell
  subsystem accepted the connection. Missing, busy and closed sessions, remote
  errors and timeouts must not cause a local check or block other results.
- Ready requires PowerShell 7.4+, inventory Debug enabled, and at least one
  visible pwsh -File process. Check ownership (same account or root) and
  PSHost pipe visibility for each script. Report inaccessible PIDs and treat
  no scripts as unverified. These checks do not open a debugger pipe.
- The prompt accepts test or test <server> after connect. A failed readiness
  check never disables read-only discovery or logs.
