function Test-TraceServer
{
    <#
    .SYNOPSIS
    Checks whether a server is ready for debugging.
    .DESCRIPTION
    Checks the existing PowerShell session, minimum version, inventory policy,
    script ownership and pipe visibility without attaching to any process.
    .PARAMETER Server
    One or more inventory entries. Accepts pipeline input.
    .PARAMETER Timeout
    Maximum seconds for all servers. Defaults to ten.
    .PARAMETER ThrottleLimit
    Maximum simultaneous probes. Defaults to 32.
    .OUTPUTS
    One result with Ready, Reason and the process IDs checked.
    .EXAMPLE
    Test-TraceServer -Server $server
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [Alias('Servers')]
        [TraceServer[]]$Server,
        [ValidateRange(1, 3600)] [int]$Timeout = 10,
        [ValidateRange(1, 1024)] [int]$ThrottleLimit = 32
    )

    begin { $serversToCheck = [Collections.Generic.List[TraceServer]]::new() }
    process { $serversToCheck.AddRange($Server) }
    end {
        if (!$serversToCheck.Count) { return }
        $results = Invoke-TraceServerCommand -Server $serversToCheck -Command ${function:Get-TraceHostInventory} `
            -Timeout $Timeout -ThrottleLimit $ThrottleLimit
        foreach ($result in $results | Sort-Object Index) {
            $probe = if (!$result.Failure) { $result.Data[0] }
            New-TraceServerCheck $result.Server $probe $result.Failure
        }
    }
}
