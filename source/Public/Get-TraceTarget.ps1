function Get-TraceTarget
{
    <#
    .SYNOPSIS
    Lists local PowerShell scripts started with -File.
    .EXAMPLE
    Get-TraceTarget | Format-Table Id, UserName, Script, Path
    #>
    & $script:DiscoveryScript | ConvertTo-TraceTarget -Server ([Environment]::MachineName)
}
