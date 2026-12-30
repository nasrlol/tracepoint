BeforeAll {
    $root = (Resolve-Path "$PSScriptRoot/../..").Path
}

Describe 'Trace entry points' {
    It 'provides Get-Help examples for <Launcher>' -ForEach @(
        @{ Launcher = 'run.ps1' }
        @{ Launcher = 'build.ps1' }
    ) {
        $help = Get-Help (Join-Path $root $Launcher) -Full
        $help.examples.example[0].code | Should -Match ([regex]::Escape($Launcher))
    }

    It 'explains commands and aliases, handles mistakes and exits on q' {
        $commands = 'help logs', 'help backtrace', 'help unknown', 'help exit', 'q', 'unknown-after-quit'
        $output = $commands | & (Get-Process -Id $PID).Path -NoProfile -File "$root/run.ps1" | Out-String
        $LASTEXITCODE | Should -Be 0
        $output | Should -Match 'Example: logs Watch-DiskSpace 5'
        $output | Should -Match 'Example: bt'
        $output | Should -Match "Unknown command 'unknown'"
        $output | Should -Match 'Example: q'
        $output | Should -Not -Match 'unknown-after-quit'
    }

    It 'rejects unknown servers consistently for logs and attach' {
        $commands = 'logs missing:944 5', 'attach missing:944', 'q'
        $output = $commands | & (Get-Process -Id $PID).Path -NoProfile -File "$root/run.ps1" | Out-String
        [regex]::Matches($output, 'Not connected to missing').Count | Should -Be 2
    }
}

Describe 'Attached transcript' {
    BeforeAll {
        . "$root/source/Trace.Client.ps1"
    }

    It 'uses the attached server and PID until detach' {
        $state = [TraceClientState]::new()
        $state.Servers = @(@{ Name = 'vm05' })
        Mock Connect-TraceTarget { 1007 }
        Mock Get-TraceLog {}
        Invoke-ClientAttach $state 'vm05:Watch-DiskSpace'
        Invoke-ClientLogs $state 'here 5'
        Should -Invoke Get-TraceLog -ParameterFilter { $server.Name -eq 'vm05' -and $name -eq '1007' }
        Should -Invoke Get-TraceLog -ParameterFilter { $Tail -eq 5 }
        Invoke-ClientDetach $state
        { Invoke-ClientLogs $state 'here' } | Should -Throw '*Attach*first*'
    }

    It 'warns once when no log is found and keeps the attachment for retry' {
        $state = [TraceClientState]::new()
        $state.CurrentServer = @{ Name = 'vm02' }
        $state.CurrentId = 994
        Mock Get-TraceLog {
            if ($Tail -eq 20) {
                throw 'Cannot read log on vm02 (Invoke-LogRotation): No log path found. Supply the log file with -Path.'
            }
        }
        Mock Write-Warning {}
        Invoke-ClientLogs $state 'here'
        Invoke-ClientLogs $state 'here 5'
        Should -Invoke Write-Warning -Exactly -Times 1 -ParameterFilter {
            $Message -eq 'Cannot read log on vm02 (Invoke-LogRotation): No log path found.'
        }
        Should -Invoke Get-TraceLog -Exactly -Times 1 -ParameterFilter { $Tail -eq 5 }
    }
}
