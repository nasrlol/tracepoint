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

    $arguments = $process.CommandLine.Split([char[]]" `t", [StringSplitOptions]::RemoveEmptyEntries)
    for ($index = 0; $index -lt $arguments.Length - 1; $index++)
    {
        if ($arguments[$index] -ne '-File')
        {
            continue
        }

        $path = $arguments[$index + 1]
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
