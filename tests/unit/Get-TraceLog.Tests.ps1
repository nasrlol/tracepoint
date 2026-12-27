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
