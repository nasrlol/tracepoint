using namespace System.Management.Automation.Language; # Parser
using namespace System.Management.Automation.Runspaces; # PSSession
using namespace System.Collections.Generic;             # List
using namespace System.Collections.Specialized;

# All public cmdlets of the Trace module, in one file during development.
# Before the release, split them back into Public/<Name>.ps1 (one file per cmdlet).

class TraceTarget
{
    [int] $Id
    # apparatnly this is usefull on servers to see to who this function belongs to 
    [string] $Script
    [string] $Path
}

function Get-TraceTarget {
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
            [TraceTarget]@{
                Id      = $proc.Id
                Script  = [IO.Path]::GetFileNameWithoutExtension($path)
                Path    = $path
            }

        }

    }
}


# Does not depend on WSMAN (winrm thing)
# Basically creates an IPC connectoin to the target id
# https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.runspaces.namedpipeconnectioninfo?view=powershellsdk-7.6.0

function Connect-TraceTarget {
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

class TraceServer
{
    [List[TraceTarget]] $Targets 
    [PSSession]         $Session
    [string]            $HostName          # ssh name, for WinRM it was ComputerName
    [int]               $Port = 22         # default ssh port
    [string]            $UserName
    [string]            $KeyFilePath
}

# TODO: global variable that tracks the server states



# Parse yml file configuration and allows us to conenct to it 

functoin Read-TraceInventory
{
    param($Group, [hashtable]$Vars, [OrderedDictionary]$Hosts)

    $vars = $Vars.Clone()
    if($Group.vars)
    {
        foreach ($k in $Group.vars.Keys)
        {
            $vars[$k] = $Group.vars[$k]
        }
    }

    if ($Group.hosts)
    {

        foreach($name in $Group.hosts.Keys)
        {
            

        }
    }
}

function Import-TraceServer
{

    param([Parameter(Mandatory)] [string]$Path)

    # import and link to the powershell yaml module for 
    # parsing the server configuration and imoporting it 
    Import-Module powershell-yaml
    $file = (Resolve-Path $Path).Path
    $dir  = Split-Path $file
    $yaml = Get-Content $file -Raw | ConverFrom-Yaml -Ordered

    if(-not $yaml.all)
    {
        throw "${file}: geen 'all:' bovenaan"

    }

    $hosts = [ordered]@{}

}

function Connect-TraceServer
{
    param([Parameter(Mandatory, ValueFromPipeline)] [TraceServer]$Server)

    # NOTE: from what i understood. it marks the part of the function that runs everytime an object get's passed in through a pipeline
    process
    {
        # null or not open
        if (-not $Server.Session -or $Server.Session.State -ne 'Opened')
        {
            try
            {
                $Server.Session = New-PSSession -HostName $Server.HostName -Port $Server.Port `
                    -UserName $Server.UserName -KeyFilePath $Server.KeyFilePath -ConnectingTimeout 5000 -ErrorAction Stop
            }
            catch
            {
                throw "$($Server.HostName):$($Server.Port): kan niet verbinden: $_"
            }
        }

        $Server
    }
}
