# Reuse the interactive pipe only when both the SSH session and PID match.
function Invoke-TracePipeCommand($id, $remote, $source, $argument)
{
    $state = $script:TraceState
    $reuse = $state.TargetId -eq $id -and $state.RemoteSession -eq $remote
    $run = {
        param($id, $reuse, $source, $argument, $session = $global:TracePipe)
        $ErrorActionPreference = 'Stop'
        if (!$reuse) {
            if ($id -lt 1 -or $id -eq $PID) { throw "Invalid target PID: $id" }
            $pipe = [System.Management.Automation.Runspaces.NamedPipeConnectionInfo]::new($id)
            $pipe.OpenTimeout = 5000
            $session = [runspacefactory]::CreateRunspace($pipe)
        }
        $command = [powershell]::Create()
        try {
            if (!$reuse) { $session.Open() }
            if ($session.RunspaceStateInfo.State -ne 'Opened') { throw 'Attach to a running script first.' }
            $command.Runspace = $session
            $null = $command.AddScript($source).AddArgument($argument)
            $result = $command.Invoke()
            if ($command.HadErrors) { throw $command.Streams.Error[0] }
            $result
        } finally {
            $command.Dispose()
            if (!$reuse) { $session.Dispose() }
        }
    }

    if ($remote) {
        Invoke-Command -Session $remote -ScriptBlock $run -ArgumentList $id,$reuse,$source,$argument -HideComputerName -ErrorAction Stop
    } else {
        & $run $id $reuse $source $argument $state.Session
    }
}
