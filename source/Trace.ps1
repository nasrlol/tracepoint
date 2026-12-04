using namespace System.Management.Automation.Language; # for the parser
using namespace System.Collections.Generic;                      # state 

# author: nasr
# description: cross platform powershell debugger that allows for reomte attaching


# NOTE: we have a annoyance currently and its that we cant complete the targeted id's that we've alrady listed. so we need a global state maybe where i
# we cache those target id's

class TraceTarget {
  [int]    $id;
  [string] $name;
}


function Trace-Gui {
  #TODO: ... 
}

function Trace-Tui {

  #TODO: read source code and display it with breakpoints viisble
}

function Trace-List-All-Targets {
  param(
    [Parameter(Mandatory)]
    [ref] $TargetsIds # this hsould be a hash set with the key as the id and the value being the refernce to the target object
  )
  # Just gets a list of all runnning processes.
  # We want to filter on poewrshell processes
  # Get-Process
  # Enter-PSHostProcessInfo

  $procInfo = Get-PSHostProcessInfo

  # cache the results in a lookupbable manner
  foreach ($proc in $procInfo) {
    [int]    $id      = $proc.ProcessId
    [string] $name    = $proc.ProcessName
    [void]($TargetIds.Add($id))
  }

  # this should be our return value in the end so we can print it out
  $proc_info

}

function Trace-Parse-Function-Crash-Output {

}

# Does not depend on WSMAN (winrm thing)
# Basically creates an IPC connectoin to the target id 
# https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.runspaces.namedpipeconnectioninfo?view=powershellsdk-7.6.0

function Trace-Attach-To-Target {
  [CmdletBinding()]
  param([Parameter(Mandatory)][int]$Id)

  Get-PSCallStack($Id)
  $file_ast = [Parser]::ParseFile()

  $file_ast;
}

function Trace-Handle-Debug-Action {
  # https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_debuggers?view=powershell-7.6
  # Set-PSBreakpoint: Sets breakpoints on lines, variables, and commands.
  # Get-PSBreakpoint: Gets breakpoints in the current session.
  # Disable-PSBreakpoint: Turns off breakpoints in the current session.
  # Enable-PSBreakpoint: Re-enables breakpoints in the current session.
  # Remove-PSBreakpoint: Deletes breakpoints from the current session.
  # Get-PSCallStack: Displays the current call stack.

  # TODO: this should have a debugger state

}


function Trace-Get-Back-Trace {
  param([Parameter(Mandatory)][int]$Id)
  # TODO: this doesnt work when in a script.
  # we need to call an api that handles this
  # because we're in a differnet runspace
  Enter-PSHostProcess -Id  $Id
  Debug-Runspace -Id 1
  Get-PSCallStack
}


function Trace-Start-Repl {

  $commands = [TraceTarget][ordered]@{
    "list"       = Trace-List-All-Targets 
    "attach"     = Trace-Attach-To-Target
    "bt"         = Trace-Get-Back-Trace
    "backtrace"  = Trace-Get-Back-Trace
  }

  
  $TraceCachedIds             = [HashSet[int]]::new()
  $AvailableCommands          = [Array[string]]::new()

  $PreviousCommands           = [List[string]]::new()
  [int]$PreviousCommandsIdx   = 0

  # REPL
  while($true)
  {

    $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    switch($key.VirtualKeyCode)
    {
      ([int][ConsoleKey]::Tab) { foreach($command in $commands) {if($key.Character -eq $command[0]) { Write-Host $command }} }

      ([int][ConsoleKey]::UpArrow) {
        if($PreviousCommandsIdx -lt $PreviousCommands.Length)
        {
          $PreviousCommands += 1;
          Write-Host $PreviousCommands[$PreviousCommandsIdx];
        }
      }

      ([int][ConsoleKey]::DownArrow){
        if($PreviousCommandsIdx -lt $PreviousCommands.Length && $PreviousCommandsIdx -gt 0)
        {
          $PreviousCommands -= 1;
          Write-Host $PreviousCommands[$PreviousCommandsIdx];
        }
      }
    }


    # Read-Host reads stdin and prints the input 'trace'
    $line = Read-Host 'trace'
    # split the commands that are passed into cmds and arguments
    $cmd, $arg = $line -split ' ', 2

    # im assuming the user pressed enter here
    {

      # --- push the last command to a history
      
      $PreviousCommands.Add($line)


      # --- clear the availabe commands list

    }

    switch($cmd)
    {

      "list"   { Trace-List-All-Targets      | Out-Host }
      "attach" { Trace-Attach-To-Target      $arg       }
      "bt"     { Trace-Get-Back-Trace        $arg       }
      "q"      { return                                 }
      "exit"   { return                                 }
    }
  }
}


Trace-Start-Repl;
