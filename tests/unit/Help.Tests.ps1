BeforeDiscovery {
    $manifest = Import-PowerShellDataFile "$PSScriptRoot/../../source/Trace.psd1"
    $exports = foreach ($name in $manifest.FunctionsToExport) { @{ Name = $name } }
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../source/Trace.psd1" -Force
}

Describe 'Trace command help' {
    It 'documents <Name> and supplies valid PowerShell examples' -ForEach $exports {
        $command = Get-Command -Module Trace -Name $Name
        $help = Get-Help $Name -Full
        $help.description.Text | Should -Not -BeNullOrEmpty
        $help.examples.example.Count | Should -BeGreaterThan 0
        foreach ($parameter in $command.ScriptBlock.Ast.Body.ParamBlock.Parameters) {
            $parameterName = $parameter.Name.VariablePath.UserPath
            $entry = $help.parameters.parameter | Where-Object Name -eq $parameterName
            $entry.description.Text | Should -Not -BeNullOrEmpty -Because "$Name needs help for -$parameterName"
        }
        foreach ($example in $help.examples.example) {
            $example.code | Should -Match "\b$Name\b"
            $parseErrors = $null
            $null = [System.Management.Automation.Language.Parser]::ParseInput(
                $example.code, [ref]$null, [ref]$parseErrors)
            $parseErrors | Should -BeNullOrEmpty
        }
    }

    It 'uses approved verbs for the public API' {
        $verbs = (Get-Verb).Verb
        foreach ($command in Get-Command -Module Trace -CommandType Function) {
            $command.Verb | Should -BeIn $verbs
            $command.Noun | Should -Match '^Trace'
        }
    }
}
