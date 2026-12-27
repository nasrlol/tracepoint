BeforeAll {
    Import-Module "$PSScriptRoot/../../source/Trace.psd1" -Force
    $reader = "$PSScriptRoot/../../source/Remote/Get-Log.ps1"
}

Describe 'Get-TraceLog' {
    It 'reads a literal file with spaces and wildcard characters in order' {
        $path = Join-Path $TestDrive 'trace [1].log'
        Set-Content -LiteralPath $path -Value (1..25)
        $lines = @(Get-TraceLog -Path $path)
        $lines.Count | Should -Be 20
        $lines[0].Line | Should -Be '6'
        $lines[-1].Line | Should -Be '25'
        $lines[0].Path | Should -Be $path
    }

    It 'resolves a literal Start-Transcript path without executing the script' {
        $path = Join-Path $TestDrive 'literal.log'
        Set-Content $path -Value 'first','second'
        $scriptPath = Join-Path $TestDrive 'literal.ps1'
        Set-Content $scriptPath -Value "throw 'never run me'`nStart-Transcript -LiteralPath '$path'"
        (& $reader -ScriptPath $scriptPath -Tail 1).Line | Should -Be 'second'
    }

    It 'resolves simple assignments and Join-Path relative to the script' {
        Set-Content "$TestDrive/join.ps1" -Value @'
$leaf = 'joined.log'
$log = Join-Path $PSScriptRoot $leaf
$null = Start-Transcript -Path $log -Append
'@
        Set-Content "$TestDrive/joined.log" -Value 'joined'
        (& $reader -ScriptPath "$TestDrive/join.ps1").Line | Should -Be 'joined'
    }

    It 'refuses a dynamic expression without running it' {
        $scriptPath = Join-Path $TestDrive 'dynamic.ps1'
        Set-Content $scriptPath -Value "Start-Transcript -Path (New-Item '$TestDrive/unwanted.log')"
        { & $reader -ScriptPath $scriptPath } | Should -Throw '*-Path*'
        Test-Path "$TestDrive/unwanted.log" | Should -BeFalse
    }

    It 'reports missing files and rejects invalid tail counts' {
        { Get-TraceLog -Path "$TestDrive/missing.log" -ErrorAction Stop } | Should -Throw '*missing.log*'
        { Get-TraceLog -Path "$TestDrive/log.txt" -Tail 0 } | Should -Throw
    }
}

Describe 'Transcript selection and pipeline output' {
    It 'rejects <Case> and suggests an explicit path' -ForEach @(
        @{ Case = 'a relative log'; Source = "Start-Transcript -Path 'relative.log'" }
        @{ Case = 'an invalid script'; Source = 'if (' }
        @{ Case = 'a nested transcript'; Source = 'if ($true) { Start-Transcript -Path "ignored.log" }' }
        @{ Case = 'an ambiguous log'; Source = "Start-Transcript -Path 'a.log'`nStart-Transcript -Path 'b.log'" }
    ) {
        Set-Content "$TestDrive/job.ps1" $Source
        { & $reader -ScriptPath "$TestDrive/job.ps1" } | Should -Throw '*-Path*'
    }

    It 'returns no records for an empty log' {
        $path = Join-Path $TestDrive empty.log
        Set-Content $path -Value '' -NoNewline
        @(Get-TraceLog -Path $path) | Should -BeNullOrEmpty
    }

    It 'uses the explicit log even with an unreadable script and keeps target metadata' {
        $path = Join-Path $TestDrive chosen.log
        Set-Content $path -Value 'first', '', 'last'
        $target = [pscustomobject]@{ Id = 42; Server = 'local'; Script = 'job'; Path = "$TestDrive/missing.ps1" }
        $rows = @($target | Get-TraceLog -Path $path -Tail 2)
        $rows.Line | Should -Be @('', 'last')
        $rows[0].Id | Should -Be 42
        $rows[0].Script | Should -Be job
        $rows[0].Server | Should -Be local
        $rows[0].Path | Should -Be $path
    }

    It 'reports a failure separately and continues to the next script' {
        Set-Content "$TestDrive/job.ps1" 'Start-Transcript -Path $missing'
        Set-Content "$TestDrive/worker.ps1" @'
$file = Join-Path $PSScriptRoot 'worker.log'
Start-Transcript -LiteralPath $file
'@
        Set-Content "$TestDrive/worker.log" 'ready'
        $inputs = @(
            [pscustomobject]@{ Id = 1; Server = 'local'; Script = 'job'; Path = "$TestDrive/job.ps1" }
            [pscustomobject]@{ Id = 2; Server = 'local'; Script = 'worker'; Path = "$TestDrive/worker.ps1" }
        )
        $rows = @($inputs | Get-TraceLog -ErrorAction SilentlyContinue -ErrorVariable failures)
        "$failures" | Should -Match 'local.*job.*-Path'
        $rows.Count | Should -Be 1
        $rows[0].Id | Should -Be 2
        $rows[0].Line | Should -Be ready
    }
}
