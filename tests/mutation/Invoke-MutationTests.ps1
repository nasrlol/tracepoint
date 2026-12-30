# Run after the unmodified unit suite passes. Each mutation changes one rule in a scratch copy.
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '../..'
$mutations = @(
    @{ Before = '$number -lt 1'; After = '$number -le 1'; Test = 'accepts port 1' }
    @{ Before = '$number -gt 65535'; After = '$number -ge 65535'; Test = 'accepts port 65535' }
    @{ Before = '[bool]::Parse($row.Debug)'; After = '[bool]$row.Debug'; Test = 'resolves keys and parses explicit booleans with a format override' }
)

foreach ($mutation in $mutations) {
    $temp = [IO.Directory]::CreateTempSubdirectory('trace-mutation-')
    try {
        Copy-Item "$root/source" $temp.FullName -Recurse -Exclude '.#*'
        $tests = New-Item -ItemType Directory -Path "$temp/tests"
        Copy-Item "$root/tests/unit" $tests.FullName -Recurse -Exclude '.#*'
        Copy-Item "$root/tests/fixtures" $tests.FullName -Recurse -Exclude '.#*'
        $file = "$temp/source/Private/Inventory/ConvertTo-TraceServer.ps1"
        $code = Get-Content -LiteralPath $file -Raw
        if ([regex]::Matches($code, [regex]::Escape($mutation.Before)).Count -ne 1) {
            throw "Expected one mutation site for $($mutation.Before)"
        }
        Set-Content -LiteralPath $file -Value $code.Replace($mutation.Before, $mutation.After)
        $result = Invoke-Pester -Path "$tests/unit" -Output None -PassThru
        if ($result.FailedContainersCount -or $result.FailedBlocksCount -or
            $mutation.Test -notin $result.Failed.ExpandedName) {
            throw "Mutation was not caught by '$($mutation.Test)': $($mutation.Before) -> $($mutation.After)"
        }
        Write-Output "Killed mutation: $($mutation.Before) -> $($mutation.After)"
    }
    finally {
        Remove-Item -LiteralPath $temp.FullName -Recurse -Force
    }
}
