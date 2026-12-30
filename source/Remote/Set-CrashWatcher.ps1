function Set-TraceCrashWatcher
{
    # Runs inside the process pipe. The action binds to the script runspace when fired.
    param([string]$ActionText)
    $ErrorActionPreference = 'Stop'
    $debugger = (Get-Runspace -Id 1).Debugger
    foreach ($bp in $debugger.GetBreakpoints()) {
        if ($bp.Variable -ne 'StackTrace' -or !$bp.Action) { continue }
        if (!$bp.Action.ToString().TrimStart().StartsWith('# Trace crash watcher v1')) { continue }
        if ($ActionText) { return 'Already watching' }
        $null = $debugger.RemoveBreakpoint($bp)
        return 'Removed'
    }
    if (!$ActionText) { return 'Not watching' }

    $directory = [IO.Path]::Combine($HOME, '.local', 'state', 'trace', 'crashes')
    $null = [IO.Directory]::CreateDirectory($directory)
    $action = [scriptblock]::Create($ActionText)
    $null = $debugger.SetVariableBreakpoint('StackTrace', 'Write', $action, $null)
    'Watching'
}
