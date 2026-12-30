BeforeAll {
    Import-Module "$PSScriptRoot/../../source/Trace.psd1" -Force
}

Describe 'Independent crash watchers' {
    It 'requires an attachment when no target is given' {
        { Watch-TraceCrash } | Should -Throw '*Attach*'
    }

    It 'refuses a disabled server before opening a pipe' {
        Set-Content "$TestDrive/disabled.csv" -Value "Name,HostName","test,localhost"
        $server = Import-TraceServer -Path "$TestDrive/disabled.csv"
        { Watch-TraceCrash -Target 123 -Server $server } | Should -Throw '*disabled*'
    }

    It 'does not install a breakpoint under WhatIf' {
        Mock Invoke-TracePipeCommand -ModuleName Trace { throw 'unexpected pipe' }
        Watch-TraceCrash -Target 123 -WhatIf
        Should -Invoke Invoke-TracePipeCommand -ModuleName Trace -Times 0 -Exactly
    }
}

Describe 'Batch watcher selection' {
    BeforeAll {
        . "$PSScriptRoot/../../source/Trace.Client.ps1"
    }

    It 'continues across hosts with matching PIDs without changing the selected target' {
        $state = [TraceClientState]::new()
        $state.Servers = @(@{Name='vm01'}, @{Name='vm02'})
        $state.CurrentServer = $state.Servers[0]
        $state.CurrentId = 777
        Mock Write-Warning {}
        Mock Watch-TraceCrash {
            [pscustomobject]@{ Server = $Server.Name; Id = $Target; Watcher = 'Watching' }
        }
        Invoke-ClientWatch $state 'crash vm01:944,missing:944,vm02:944'
        Should -Invoke Watch-TraceCrash -Exactly -Times 1 -ParameterFilter { $Server.Name -eq 'vm01' -and $Target -eq 944 }
        Should -Invoke Watch-TraceCrash -Exactly -Times 1 -ParameterFilter { $Server.Name -eq 'vm02' -and $Target -eq 944 }
        Should -Invoke Write-Warning -Exactly -Times 1
        $state.CurrentServer.Name | Should -Be vm01
        $state.CurrentId | Should -Be 777
    }
}
