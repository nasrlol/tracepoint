# A request owns its command. The caller owns the PSSession.
function Start-TraceServerCommand([TraceServer]$Server, [string]$Source)
{
    $request = [pscustomobject]@{
        Server = $Server
        Command = $null
        Pending = $null
        Failure = $null
        Index = 0
    }

    if ($Server.Session.State -ne 'Opened') {
        $request.Failure = 'No open PowerShell session. Check SSH and the powershell subsystem.'
    } elseif ($Server.Session.Runspace.RunspaceAvailability -ne 'Available') {
        $request.Failure = 'PowerShell session is busy.'
    } else {
        try {
            $request.Command = [powershell]::Create()
            $request.Command.Runspace = $Server.Session.Runspace
            $null = $request.Command.AddScript($Source, $true)
            $request.Pending = $request.Command.BeginInvoke()
        } catch {
            $request.Failure = $_.Exception.Message
        }
    }
    return $request
}

function Receive-TraceServerCommand($Request)
{
    $data = $null
    $failure = $Request.Failure
    if (!$failure) {
        try {
            if (!$Request.Pending.IsCompleted) {
                throw 'Server command timed out.'
            }
            $data = $Request.Command.EndInvoke($Request.Pending)
            if ($Request.Command.HadErrors) { throw $Request.Command.Streams.Error[0] }
        } catch {
            $failure = $_.Exception.Message
        }
    }
    [pscustomobject]@{ Server = $Request.Server; Index = $Request.Index; Data = $data; Failure = $failure }
}

function Close-TraceServerCommand($Request)
{
    if (!$Request.Command) { return }
    if (!$Request.Pending -or $Request.Pending.IsCompleted) {
        $Request.Command.Dispose()
        return
    }

    # Waiting for Stop or Dispose can block indefinitely on a frozen SSH host.
    try { $null = $Request.Command.BeginStop($null, $null) }
    catch { Write-Verbose "Could not cancel command on $($Request.Server.Name): $_" }
}

function Invoke-TraceServerCommand
{
    param(
        [TraceServer[]]$Server,
        [scriptblock]$Command,
        [int]$Timeout = 10,
        [ValidateRange(1, 1024)] [int]$ThrottleLimit = 32
    )

    $source = $Command.ToString()
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $active = @{}
    $next = 0

    try {
        while ($next -lt $Server.Count -or $active.Count) {
            while ($next -lt $Server.Count -and $active.Count -lt $ThrottleLimit) {
                if ($clock.Elapsed.TotalSeconds -ge $Timeout) {
                    $request = @{ Server = $Server[$next]; Index = $next; Failure = 'Server command timed out before starting.' }
                    Receive-TraceServerCommand $request
                } else {
                    $active[$next] = Start-TraceServerCommand $Server[$next] $source
                    $active[$next].Index = $next
                }
                $next++
            }

            # Collect finished hosts first. One frozen host occupies only its own slot.
            $expired = $clock.Elapsed.TotalSeconds -ge $Timeout
            foreach ($index in @($active.Keys)) {
                $request = $active[$index]
                if (!$expired -and !$request.Failure -and !$request.Pending.IsCompleted) { continue }

                $result = Receive-TraceServerCommand $request
                Close-TraceServerCommand $request
                $active.Remove($index)
                $result
            }
            if ($active.Count -and ($next -eq $Server.Count -or $active.Count -eq $ThrottleLimit)) {
                Start-Sleep -Milliseconds 10
            }
        }
    } finally {
        foreach ($request in $active.Values) { Close-TraceServerCommand $request }
    }
}
