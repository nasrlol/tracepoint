@{
    RootModule           = 'Trace.Library.psm1'
    ModuleVersion        = '0.1.0'
    GUID                 = '95706d6f-e1fc-4927-9426-4b4f5b5416b8'
    Author               = 'nasr'
    Description          = 'Cross platform PowerShell debugger that allows for remote attaching'
    PowerShellVersion    = '7.4'
    CompatiblePSEditions = 'Core'

    # keep in sync with Export-ModuleMember in Trace.Library.psm1
    FunctionsToExport    = 'Import-TraceServer', 'Connect-TraceServer', 'Connect-TraceTarget', 'Disconnect-TraceTarget', 'Get-TraceCallStack', 'Get-TraceTarget', 'Find-TraceScript', 'Get-TraceLog'
    CmdletsToExport      = @()
    AliasesToExport      = @()
    VariablesToExport    = @()
}
