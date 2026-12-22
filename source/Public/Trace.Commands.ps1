using namespace System.Management.Automation.Language;  # Parser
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
    [string]            $Name
    [bool]              $Debug
    [List[TraceTarget]] $Targets
    [PSSession]         $Session
    [string]            $HostName          # ssh name, for WinRM it was ComputerName
    [int]               $Port = 22         # default ssh port
    [string]            $UserName
    [string]            $KeyFilePath
}

# TODO: global variable that tracks the server states


function Import-TraceServer
{
    <#
    .EXAMPLE
    Import-TraceServer ./fleet.yml | Connect-TraceServer
    .EXAMPLE
    Import-TraceServer ./my-config -Format SSHConfig
    #>
    param(
        [Parameter(Mandatory)] [string]$Path,
        # NOTE: restrictr parameters to these values
        [ValidateSet('Yaml','Ini','SSHConfig','Json','Csv','Psd1','Hcl','Toml','Xml','Text','Env')]
        [string]$Format = (Get-FileFormat $Path)
    )

    $ErrorActionPreference = 'Stop'
    $file = (Resolve-Path -LiteralPath $Path).ProviderPath
    $dir = Split-Path $file
    if ($Format -eq 'SSHConfig') { $dir = $HOME }

    $rows = & "Read-${Format}Inventory" $file
    if (-not $rows) { throw "${file}: empty inventory" }

    # Check the whole file before we pipe anything into Connect-TraceServer.
    $servers = [ordered]@{}
    foreach ($row in $rows)
    {
        $name = [string]($row.Name ?? $row.HostName)
        $hostname = $row.HostName ?? $name
        $port = $row.Port ?? 22
        $debugValue = $row.Debug ?? $false

        if ($name -notmatch '^\S+$' -or $hostname -notmatch '^\S+$')
        {
            throw "${file}: missing or invalid server name"
        }
        if ($servers.Contains($name)) { throw "${file}: duplicate server $name" }
        if ($port -notmatch '^\d{1,5}$' -or -not ($port -as [uint16]))
        {
            throw "${file}: invalid port for $name"
        }

        # In a CSV even "false" is a non-empty string, so [bool]"false" gives us true.
        if ($Format -in 'Csv','Ini','Env','Xml') { $debugValue = [bool]::Parse($debugValue) }
        if ($debugValue -isnot [bool]) { throw "${file}: invalid Debug for $name" }

        $key = $row.KeyFilePath
        if ($key)
        {
            if ($key.StartsWith('~/')) { $key = Join-Path $HOME $key.Substring(2) }
            $key = [IO.Path]::GetFullPath($key, $dir)
        }

        $servers[$name] = [TraceServer]@{
            Name        = $name
            HostName    = $hostname
            Port        = $port
            Debug       = $debugValue
            UserName    = $row.UserName
            KeyFilePath = $key
        }
    }

    $servers.Values
}

function Connect-TraceServer
{
    param([Parameter(Mandatory, ValueFromPipeline)] [TraceServer]$Server)

    # NOTE: from what I understood. it marks the part of the function that runs everytime an object get's passed in through a pipeline
    process
    {
        # null or not open
        if (-not $Server.Session -or $Server.Session.State -ne 'Opened')
        {
            try
            {
                $options = @{}
                if ($Server.UserName) { $options.UserName = $Server.UserName }
                if ($Server.KeyFilePath) { $options.KeyFilePath = $Server.KeyFilePath }
                $Server.Session = New-PSSession -HostName $Server.HostName -Port $Server.Port `
                    @options -ConnectingTimeout 5000 -ErrorAction Stop
            }
            catch
            {
                throw "$($Server.HostName):$($Server.Port): kan niet verbinden: $_"
            }
        }

        $Server
    }
}
