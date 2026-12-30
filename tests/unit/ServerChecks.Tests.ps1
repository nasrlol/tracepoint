BeforeAll {
    Import-Module "$PSScriptRoot/../../source/Trace.psd1" -Force
}

Describe 'Server checks' {
    It 'reports every disconnected server without a local probe' {
        Set-Content "$TestDrive/hosts.txt" -Value 'one','two'
        $servers = Import-TraceServer "$TestDrive/hosts.txt"
        $rows = @($servers | Test-TraceServer)
        $rows.Server | Should -Be @('one','two')
        $rows[0].Subsystem | Should -BeFalse
        $rows[1].Ready | Should -BeFalse
        $rows[1].Reason | Should -Match 'session'
        (Test-TraceServer $servers[0]).Reason | Should -Be $rows[0].Reason
    }

    It 'rejects a nonpositive timeout' {
        Set-Content "$TestDrive/hosts.txt" 'one'
        $server = Import-TraceServer "$TestDrive/hosts.txt"
        { Test-TraceServer -Servers $server -Timeout 0 } | Should -Throw
    }
}

Describe 'Readiness criteria' {
    It 'reports version, ownership and missing sockets separately' {
        InModuleScope Trace {
            $server = [TraceServer]@{ Name = 'vm02'; Debug = $true }
            $probe = @{
                VersionOK = $false
                AccessibleIds = @(100)
                DeniedIds = @(101)
                HiddenPipeIds = @(102)
            }
            $check = New-TraceServerCheck $server $probe
            $check.Ready | Should -BeFalse
            $check.Reason | Should -Match '7.4'
            $check.Reason | Should -Match '101'
            $check.Reason | Should -Match '102'
        }
    }

    It 'reports a timeout without waiting on the other hosts' {
        InModuleScope Trace {
            $item = @{
                Server = [TraceServer]@{ Name = 'slow'; Debug = $true }
                Pending = @{ IsCompleted = $false }
            }
            (Receive-TraceServerCommand $item).Failure | Should -Match 'timed out'
        }
    }
}

Describe 'Fleet command interface' {
    It 'keeps the previous names as aliases of the pipeline commands' {
        (Get-Alias Find-TraceScriptParallel).Definition | Should -Be Find-TraceScript
        (Get-Alias Test-TraceServerParallel).Definition | Should -Be Test-TraceServer
    }

    It 'reports every offline server for arrays and pipelines' {
        Set-Content "$TestDrive/offline.txt" -Value 'alpha','beta'
        $servers = Import-TraceServer "$TestDrive/offline.txt"
        $rows = @(Test-TraceServer -Server $servers -ThrottleLimit 1)
        $rows.Server | Should -Be @('alpha','beta')
        $servers | Find-TraceScript -ErrorAction SilentlyContinue -ErrorVariable errors
        "$errors" | Should -Match 'alpha'
        "$errors" | Should -Match 'beta'
    }

    It 'keeps internal helpers private' {
        $names = (Get-Command -Module Trace).Name
        $names | Should -Not -Contain Invoke-TraceServerCommand
        $names | Should -Not -Contain Get-TraceHostInventory
        $names | Should -Not -Contain ConvertTo-TraceServer
    }
}
