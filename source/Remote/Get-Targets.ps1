# Runs locally or via Invoke-Command -FilePath, without the Trace module.
foreach ($hostProcess in Get-PSHostProcessInfo)
{
    if ($hostProcess.ProcessId -eq $PID)
    {
        continue
    }

    # The process can exit between discovery and Get-Process.
    $process = Get-Process -Id $hostProcess.ProcessId -IncludeUserName -ErrorAction SilentlyContinue
    if (-not $process -or -not $process.CommandLine)
    {
        continue
    }

    # On Linux CommandLine joins arguments with spaces and loses path boundaries.
    # procfs preserves them even when a script also has its own arguments.
    if ($IsLinux) {
        try {
            $arguments = [IO.File]::ReadAllText("/proc/$($process.Id)/cmdline").Split([char]0)
        }
        catch [System.IO.IOException], [System.UnauthorizedAccessException] {
            continue
        }
    } else {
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
        [pscustomobject]@{
            Id          = $process.Id
            UserName    = $process.UserName
            ProcessName = $process.ProcessName
            Script      = [IO.Path]::GetFileNameWithoutExtension($path)
            Path        = $path
        }
        break
    }
}
