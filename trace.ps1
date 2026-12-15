#!/usr/bin/env pwsh
# Opens an interactive pwsh with the Trace module loaded: ./trace.ps1
# pwsh itself is the REPL (history and Tab completion come from PSReadLine).
pwsh -NoExit -Command "Import-Module '$(Join-Path $PSScriptRoot 'source/Trace.psd1')' -Force"
