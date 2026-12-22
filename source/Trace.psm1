using namespace System.Management.Automation.Language; # Ast
using namespace System.Collections.Generic;            # List

# author: nasr
# description: cross platform powershell debugger that allows for reomte attaching


class Breakpoint {
    [int] $Line;
    [Ast] $Ast;    # the ast node the breakpoint sits on (base type, holds any node)

    Breakpoint([int]$line, [Ast]$ast) {
        $this.Line = $line;
        $this.Ast  = $ast;
    }
}

# debugger state, keeps track of the breakpoints set on a target
class DebugState {
    [List[Breakpoint]] $Breakpoints = [List[Breakpoint]]::new();

    [void] SetBreakpoint([int]$line, [Ast]$ast) {
        $this.Breakpoints.Add([Breakpoint]::new($line, $ast));
    }

    [Breakpoint[]] GetBreakpoints() {
        return $this.Breakpoints.ToArray();
    }
}



$private = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'Private') -Recurse -Filter *.ps1 -ErrorAction SilentlyContinue)
foreach ($file in $private) {
    . $file.FullName
}

# All public cmdlets live in Public/Trace.Commands.ps1 during development.
. (Join-Path $PSScriptRoot 'Public/Trace.Commands.ps1')



# Only these are visible to whoever imports the module (keep in sync with FunctionsToExport in Trace.psd1).
Export-ModuleMember -Function 'Get-TraceTarget', 'Connect-TraceTarget', 'Get-TraceCallStack', 'Import-TraceServer', 'Connect-TraceServer'
