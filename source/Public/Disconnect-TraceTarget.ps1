function Disconnect-TraceTarget
{
    $state = $script:TraceState
    if ($state.Session)
    {
        $state.Session.Dispose()
        $state.Session = $null
        $state.TargetId = 0
    }
}
