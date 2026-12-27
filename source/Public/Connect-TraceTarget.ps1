using namespace System.Collections.Generic
using namespace System.Management.Automation.Language
using namespace System.Management.Automation.Runspaces

function Connect-TraceTarget
{
    param(
        [Parameter(Mandatory, Position=0)]
        [Alias('Id', 'Name')]
        [ArgumentCompleter({
            $prefix = $args[2]
            $suggestions = [List[string]]::new()
            foreach ($process in Get-TraceTarget)
            {
                $choices = $process.Script, $process.ProcessName, [string]$process.Id
                foreach ($choice in $choices)
                {
                    if ($choice -like "$prefix*" -and $choice -notin $suggestions)
                    {
                        $suggestions.Add($choice)
                    }
                }
            }
            $suggestions.Sort()
            return $suggestions
        })]
        [string]$Target
    )

    $id = 0
    if (-not [int]::TryParse($Target, [ref]$id))
    {
        $ids = [List[int]]::new()
        foreach ($process in Get-TraceTarget)
        {
            $fileName = $process.Script + '.ps1'
            if ($Target -eq $process.Script -or
                $Target -eq $fileName -or
                $Target -eq $process.ProcessName)
            {
                $ids.Add($process.Id)
            }
        }

        if ($ids.Count -eq 0)
        {
            throw "No running script named $Target"
        }
        if ($ids.Count -gt 1)
        {
            throw "Multiple matches for $Target. Specify a PID: $($ids -join ', ')"
        }
        $id = $ids[0]
    }

    if ($id -lt 1 -or $id -eq $PID) { throw "Invalid target PID: $id" }
    $state = $script:TraceState
    if ($state.TargetId -eq $id -and $state.Session.RunspaceStateInfo.State -eq 'Opened')
    {
        return
    }

    $pipe = [NamedPipeConnectionInfo]::new($id)
    $pipe.OpenTimeout = 5000
    $session = [RunspaceFactory]::CreateRunspace($pipe)
    try
    {
        $session.Open()
    }
    catch
    {
        $session.Dispose()
        throw
    }

    # Keep the previous connection until the new one succeeds.
    Disconnect-TraceTarget
    $state.TargetId = $id
    $state.Session = $session


    # build debug information
    {
        $tokens = $null
        $errors = $null
        $path = (Resolve-Path ./main.ps1).ProviderPath
        $null = [Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
    }
}
