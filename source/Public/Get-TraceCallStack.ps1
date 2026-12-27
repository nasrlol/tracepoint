function Get-TraceCallStack
{
    param([int]$Id)

    if ($PSBoundParameters.ContainsKey('Id'))
    {
        Connect-TraceTarget -Id $Id
    }

    $session = $script:TraceState.Session
    if ($null -eq $session -or $session.RunspaceStateInfo.State -ne 'Opened')
    {
        throw 'Attach to a running script first.'
    }

    $command = [powershell]::Create()
    try
    {
        $command.Runspace = $session
        $path = Join-Path $PSScriptRoot '../Remote/Get-CallStack.ps1'
        $null = $command.AddScript([IO.File]::ReadAllText($path))
        $frames = $command.Invoke()
        if ($command.HadErrors) { throw $command.Streams.Error[0] }
        return $frames
    }
    finally
    {
        $command.Dispose()
    }
}
