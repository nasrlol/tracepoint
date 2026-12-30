function Save-TraceSnapshot
{
    # Trace crash watcher v1
    # Run in a child scope so reporting never overwrites the script's variables.
    & {
        $temp = $null
        try {
            $record = if ($global:Error.Count) { $global:Error[0] }
            $ErrorActionPreference = 'Stop'
            $frames = @(Get-PSCallStack | Where-Object ScriptName |
                Select-Object Command, ScriptName, ScriptLineNumber)
            if (!$frames.Count) { return }

            # Never serialize arbitrary objects or error text from the target.
            $variables = @{}
            foreach ($variable in Get-Variable) {
                if ($variable.Name -in 'PID','true','false','IsLinux','IsMacOS','IsWindows','IsCoreCLR') { continue }
                if ($variable.Name -like '*password*' -or $variable.Name -like '*secret*' -or
                    $variable.Name -like '*token*' -or $variable.Name -like '*key*') { continue }
                $value = $variable.Value
                if ($value -is [int] -or $value -is [long] -or $value -is [double] -or
                    $value -is [decimal] -or $value -is [bool]) {
                    $variables[$variable.Name] = $value
                }
            }

            $snapshot = [ordered]@{
                Version = 1
                Time = [DateTime]::UtcNow.ToString('o')
                Id = $PID
                Script = $frames[0].ScriptName
                Line = $frames[0].ScriptLineNumber
                ErrorType = if ($record -and $record.Exception) { $record.Exception.GetType().FullName }
                Variables = $variables
                CallStack = $frames
            }
            $bytes = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $snapshot -Depth 5 -Compress))

            # Bound repeated errors to eight slots per process, published atomically.
            $domain = [AppDomain]::CurrentDomain
            $slot = [int]$domain.GetData('Trace.Crash.Slot')
            $domain.SetData('Trace.Crash.Slot', (($slot + 1) % 8))
            $instance = (Get-Process -Id $PID).StartTime.ToUniversalTime().Ticks
            $directory = [IO.Path]::Combine($HOME, '.local', 'state', 'trace', 'crashes')
            $path = [IO.Path]::Combine($directory, "$PID-$instance-$slot.json")
            $temp = "$path.$([guid]::NewGuid()).tmp"
            $options = [IO.FileStreamOptions]::new()
            $options.Mode = 'CreateNew'
            $options.Access = 'Write'
            if (!$IsWindows) { $options.UnixCreateMode = 'UserRead, UserWrite' }
            $stream = [IO.FileStream]::new($temp, $options)
            try {
                $stream.Write($bytes, 0, $bytes.Length)
                $stream.Flush($true)
            } finally {
                $stream.Dispose()
            }
            [IO.File]::Move($temp, $path, $true)
        } catch {
            # Keep the target running even when its report directory is unavailable.
            if ($temp -and [IO.File]::Exists($temp)) {
                try { [IO.File]::Delete($temp) } catch { return }
            }
        }
    }
}
