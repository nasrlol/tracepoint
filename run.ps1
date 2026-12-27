#!/usr/bin/env pwsh

<#
.SYNOPSIS
Starts the Trace interactive client.
.DESCRIPTION
Type help for commands or help logs for an example. Use q to detach and
stop fixtures started by this client. For PowerShell pipelines, import
./source/Trace.psd1 directly.
.EXAMPLE
./run.ps1

At the trace prompt, try start Watch-DiskSpace, list, logs Watch-DiskSpace 5, then q.
#>
& "$PSScriptRoot/source/Trace.Client.ps1" @args
