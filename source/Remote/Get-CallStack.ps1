function Get-TraceHostStack
{
    # Runspace 1 runs the script. Our pipe has its own runspace.
    $target = Get-Runspace -Id 1
    $target.Debugger.GetCallStack() | Select-Object Command, ScriptName, ScriptLineNumber
}
