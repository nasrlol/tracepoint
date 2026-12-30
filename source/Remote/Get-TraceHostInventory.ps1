using Collections.Generic.List;

function Get-TraceHostInventory
{
    # This entire function is sent to the server. Keep its parser self-contained.
    function Get-ScriptPath($process)
    {
        # On Linux CommandLine joins arguments with spaces and loses path boundaries.
        # procfs preserves them even when a script also has its own arguments.
        if ($IsLinux) {
            try {
                $arguments = [IO.File]::ReadAllText("/proc/$($process.Id)/cmdline").Split([char]0)
            }
            catch [System.IO.IOException] {
                return
            }
        } else {
            if (!$process.CommandLine) { return }
            $arguments = [regex]::Matches($process.CommandLine, '"[^"]*"|\S+').Value -replace '^"|"$', ''
        }
        for ($index = 0; $index -lt $arguments.Length - 1; $index++)
        {
            if ($arguments[$index] -in '-Command', '-c', '-EncodedCommand', '-enc') { break }
            if ($arguments[$index] -ne '-File')
            {
                continue
            }

            $path = $arguments[$index + 1]
            if (-not $path -or $path -eq '-') { break }
            return $path
        }
    }

    $ErrorActionPreference = 'Stop'
    $userName = [Environment]::UserName
    $rootUser = !$IsWindows -and $userName -ceq 'root'
    $visible = [Collections.Generic.HashSet[int]]::new()
    foreach ($hostProcess in Get-PSHostProcessInfo) {
        $null = $visible.Add($hostProcess.ProcessId)
    }

    # Look beyond visible pipes so the readiness check can explain missing scripts.
    $accessible = [List[int]]::new()
    $denied = [List[int]]::new()
    $hidden = [List[int]]::new()
    $targets = foreach ($process in Get-Process -Name pwsh -IncludeUserName) {
        if ($process.Id -eq $PID) { continue }
        try {
            $path = Get-ScriptPath $process
        } catch [UnauthorizedAccessException] {
            $denied.Add($process.Id)
            continue
        }
        if (!$path) { continue }

        $owner = $process.UserName
        if ($IsWindows -and $owner) { $owner = $owner.Split('\')[-1] }
        $hasPipe = $visible.Contains($process.Id)
        if (!$rootUser -and $owner -cne $userName) {
            $denied.Add($process.Id)
        } elseif (!$hasPipe) {
            $hidden.Add($process.Id)
        } else {
            $accessible.Add($process.Id)
        }

        if ($hasPipe) {
            [pscustomobject]@{
                Id          = $process.Id
                UserName    = $process.UserName
                ProcessName = $process.ProcessName
                Script      = [IO.Path]::GetFileNameWithoutExtension($path)
                Path        = $path
            }
        }
    }

    [pscustomobject]@{
        Version       = $PSVersionTable.PSVersion.ToString()
        VersionOK     = $PSVersionTable.PSVersion -ge [version]'7.4'
        UserName      = $userName
        AccessibleIds = $accessible.ToArray()
        DeniedIds     = $denied.ToArray()
        HiddenPipeIds = $hidden.ToArray()
        Targets       = @($targets)
    }
}
