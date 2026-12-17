using namespace System.Management.Automation.Language; # Parser

# All public cmdlets of the Trace module, in one file during development.
# Before the release, split them back into Public/<Name>.ps1 (one file per cmdlet).

class TraceTarget
{
    [int] $Id
    [string] $User # apparatnly this is usefull on servers to see to who this function belongs to 
    [string] $Name
    [string] $Path
    # NOTE: I don't know yet how usefull this is going to be if we are just going to be reading script blocks and breaking on lines
    []
}

class TraceSession
{
    [List[TraceTarget]] $Targets 
    [PSSession]         $Session

}

function Get-TraceTarget {
    [CmdLetBinding()]
    param()

    # Just gets a list of all runnning processes.
    # We want to filter on poewrshell processes
    # Get-Process
    # Enter-PSHostProcessInfo

    # cache the results in a lookupbable manner
    foreach ($hostProc in Get-PSHostProcessInfo) {

        # us being in the process list confuses me at the moment :)  
        if($hostProc.ProcessId -eq $PID)
        {
            continue
        }

        $proc = Get-Process -Id $hostProc.ProcessId -IncludeUserName -ErrorAction SilentlyContinue
        if (-not $proc)
        {
            continue
        }

        $path = $null
        if ($proc.CommandLine -match '-File\s+(\S+)')
        {
            $path = $Matches[1]
        }

        [TraceTarget]@{
             Id      = $proc.Id
             Name    = $proc.ProcessName
             User    = $proc.UserName
             Path    = $path
        }
    }
}


# Does not depend on WSMAN (winrm thing)
# Basically creates an IPC connectoin to the target id
# https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.runspaces.namedpipeconnectioninfo?view=powershellsdk-7.6.0

function Connect-TraceTarget {
    [CmdletBinding()]
    param([Parameter(Mandatory)][int]$Id)

    Get-PSCallStack($Id)
    $file_ast = [Parser]::ParseFile()

    $file_ast;
}


function Get-TraceCallStack {
    param([Parameter(Mandatory)][int]$Id)
    # TODO: this doesnt work when in a script.
    # we need to call an api that handles this
    # because we're in a differnet runspace
    Enter-PSHostProcess -Id  $Id
    Debug-Runspace -Id 1
    Get-PSCallStack
}


function Connect-To-Remote {


}
