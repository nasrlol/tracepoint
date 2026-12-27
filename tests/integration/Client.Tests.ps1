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
}
