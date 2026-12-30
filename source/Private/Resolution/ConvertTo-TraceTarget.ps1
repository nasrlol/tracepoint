function ConvertTo-TraceTarget
{
    param(
        [Parameter(Mandatory, ValueFromPipeline)] [psobject]$InputObject,
        [Parameter(Mandatory)] [string]$Server,
        [System.Management.Automation.Runspaces.PSSession]$Session
    )

    process
    {
        [TraceTarget]@{
            Server      = $Server
            Session     = $Session
            Id          = $InputObject.Id
            UserName    = $InputObject.UserName
            ProcessName = $InputObject.ProcessName
            Script      = $InputObject.Script
            Path        = $InputObject.Path
        }
    }
}
