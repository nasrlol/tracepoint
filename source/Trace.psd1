@{
    RootModule           = 'Trace.Library.psm1'
    ModuleVersion        = '0.1.0'
    GUID                 = '95706d6f-e1fc-4927-9426-4b4f5b5416b8'
    Author               = 'nasr'
    Description          = 'Cross platform PowerShell debugger that allows for remote attaching'
    PowerShellVersion    = '7.4'
    CompatiblePSEditions = 'Core'

    # The only export list: add new public functions here.
    FunctionsToExport    = @(
        'Import-TraceServer', 'Connect-TraceServer', 'Test-TraceServer'
        'Find-TraceScript', 'Get-TraceTarget', 'Get-TraceLog'
        'Connect-TraceTarget', 'Disconnect-TraceTarget', 'Get-TraceCallStack'
        'Watch-TraceCrash', 'Get-TraceCrash'
    )
    CmdletsToExport      = @()
    AliasesToExport      = @(
        'Find-TraceScriptParallel', 'Test-TraceServerParallel'
        'Test-TraceServersParallel', 'Test-TraceServerParlallel'
    )
    VariablesToExport    = @()
}
