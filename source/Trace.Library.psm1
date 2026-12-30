using namespace System.Management.Automation;           # Breakpoint
using namespace System.Management.Automation.Language;  # Ast, Token, Parser
using namespace System.Management.Automation.Runspaces; # PSSession
using namespace System.Collections.Generic;             # List

# author: nasr
# description: cross platform powershell debugger that allows for remote attaching

class TraceScript
{
    [string] $Path
    [Token[]] $tokens
    [TraceDebugInfo] $DbgInfo
}

class TraceTarget
{
    hidden [PSSession] $Session
    [int] $Id
    [string] $Server
    [string] $UserName
    [string] $ProcessName
    [string] $Script
    [string] $Path
    [List[TraceScript]] $ImportedScripts
    [List[TraceScript]] $RootScripts
}

class TraceServer
{
    [string]            $Name
    [bool]              $Debug
    [List[TraceTarget]] $Targets
    [PSSession]         $Session
    [string]            $HostName
    [int]               $Port = 22
    [string]            $UserName
    [string]            $KeyFilePath
}

# Debugger state, keeps track of the breakpoints set on a target
class TraceDebugInfo
{
    [int] $TargetId # PID of the attached process
    [Runspace] $Session
    [PSSession] $RemoteSession
    [List[Breakpoint]] $Breakpoints = [List[Breakpoint]]::new();

    [Ast] $Ast;

    # TODO: this only records the breakpoint, it is not set in the target yet.
    [void] SetBreakpoint([int]$line, [Ast]$ast)
    {
        $this.Breakpoints.Add([LineBreakpoint]::new($ast.Extent.File, $line));
    }

    [void] SetBreakpoint([string]$path, [int]$line)
    {
        $this.SetBreakpoint([LineBreakpoint]::new($path, $line));
    }

    [void] SetBreakpoint([Breakpoint]$bp)
    {
        $this.Breakpoints.Add($bp);
    }

    [void] RemoveBreakpoint([Breakpoint]$bp)
    {
        $null = $this.Breakpoints.Remove($bp);
    }

    [Breakpoint[]] GetBreakpoints()
    {
        return $this.Breakpoints.ToArray();
    }
}


# Shared by the Trace commands in this PowerShell session.
$script:TraceState = [TraceDebugInfo]::new()

foreach ($file in Get-ChildItem "$PSScriptRoot/Private", "$PSScriptRoot/Remote/Get-TraceHostInventory.ps1", "$PSScriptRoot/Remote/Get-CallStack.ps1", "$PSScriptRoot/Public" -Recurse -Filter '*.ps1')
{
    . $file.FullName
}

Set-Alias -Name Find-TraceScriptParallel -Value Find-TraceScript
Set-Alias -Name Test-TraceServerParallel -Value Test-TraceServer
Set-Alias -Name Test-TraceServersParallel -Value Test-TraceServer
Set-Alias -Name Test-TraceServerParlallel -Value Test-TraceServer

# Keep the export list in one place, including when loading the .psm1 directly.
$manifest = Import-PowerShellDataFile "$PSScriptRoot/Trace.psd1"
Export-ModuleMember -Function $manifest.FunctionsToExport -Alias $manifest.AliasesToExport

$ExecutionContext.SessionState.Module.OnRemove = { Disconnect-TraceTarget }
