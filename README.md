# Trace

Run `./trace.ps1` from the development shell to open the test REPL.

```text
servers
start Invoke-Mule
list
stop
q
```

Use `start` for all fixtures, `servers <path>` for another inventory and `help` for the full command list. Quitting stops fixtures started by the REPL. The `attach` and `bt` commands are experimental.

For a regular PowerShell session, run `Import-Module ./source/Trace.psd1`.
