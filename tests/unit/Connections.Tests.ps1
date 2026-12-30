BeforeAll {
    Import-Module "$PSScriptRoot/../../source/Trace.psd1" -Force
}

Describe 'Connect-TraceServer' {
    It 'passes SSH options and continues after each connection failure' {
        Set-Content "$TestDrive/hosts.csv" @'
Name,HostName,Port,UserName,KeyFilePath
lab,one.example,2222,reader,./key
other,two.example,22,,
'@
        Mock New-PSSession -ModuleName Trace { throw 'unreachable' }
        $servers = Import-TraceServer "$TestDrive/hosts.csv"
        $connected = @($servers | Connect-TraceServer -ErrorAction SilentlyContinue -ErrorVariable failures)
        $connected | Should -BeNullOrEmpty
        "$failures" | Should -Match 'lab.*one.example:2222.*unreachable'
        "$failures" | Should -Match 'other.*two.example:22.*unreachable'
        Should -Invoke New-PSSession -ModuleName Trace -Times 1 -Exactly -ParameterFilter {
            $HostName -eq 'one.example' -and $Port -eq 2222 -and $UserName -eq 'reader' -and
            $KeyFilePath -eq (Join-Path $TestDrive 'key')
        }
        Should -Invoke New-PSSession -ModuleName Trace -Times 1 -Exactly -ParameterFilter {
            $HostName -eq 'two.example' -and -not $UserName -and -not $KeyFilePath
        }
    }
}

Describe 'Local attachment' {
    It 'rejects invalid process IDs before opening a pipe' {
        foreach ($id in 0, -1, $PID) {
            { Connect-TraceTarget -Id $id } | Should -Throw "*Invalid target PID: $id*"
        }
    }

    It 'rejects missing and ambiguous script names' {
        Mock Get-TraceTarget -ModuleName Trace {
            [pscustomobject]@{ Script = 'worker'; Id = 101 }
            [pscustomobject]@{ Script = 'worker'; Id = 102 }
        }
        { Connect-TraceTarget -Name missing } | Should -Throw '*No running script named missing*'
        { Connect-TraceTarget worker.ps1 } | Should -Throw '*101, 102*'
    }

    It 'reports a PID that does not exist on this machine' {
        # Above the highest PID Linux can assign (4194304).
        { Connect-TraceTarget -Id 2000000000 } | Should -Throw '*No local process with PID 2000000000*'
    }

    It 'allows repeated disconnects and reports a missing attachment' {
        Disconnect-TraceTarget
        Disconnect-TraceTarget
        { Get-TraceCallStack } | Should -Throw '*Attach*first*'
    }
}
