using namespace System.Management.Automation.Language

# Self-contained so Invoke-Command can send it to an unmodified PowerShell host.
param([string]$ScriptPath, [string]$Path, [int]$Tail = 20)
$ErrorActionPreference = 'Stop'

function Resolve-PathExpression
{
    param($Node, $Values)

    if ($Node -is [StringConstantExpressionAst]) { return $Node.Value }
    if ($Node -is [VariableExpressionAst]) { return $Values[$Node.VariablePath.UserPath] }
    if ($Node -is [CommandExpressionAst]) { return Resolve-PathExpression $Node.Expression $Values }

    # A directory selected by "if ($env:DIR) { $env:DIR } else { ... }".
    if ($Node -is [IfStatementAst] -and $Node.Clauses.Count -eq 1)
    {
        $clause = $Node.Clauses[0]
        if ($clause.Item1 -isnot [PipelineAst] -or $clause.Item2.Statements.Count -ne 1 -or
            $Node.ElseClause.Statements.Count -ne 1) { return }
        $test = $clause.Item1.GetPureExpression()
        $branch = $clause.Item2.Statements[0]
        if ($test -isnot [VariableExpressionAst] -or $test.VariablePath.UserPath -notlike 'env:*' -or
            $branch -isnot [PipelineAst] -or $branch.GetPureExpression() -isnot [VariableExpressionAst] -or
            $branch.GetPureExpression().VariablePath.UserPath -cne $test.VariablePath.UserPath) { return }
        $directory = [Environment]::GetEnvironmentVariable($test.VariablePath.UserPath.Substring(4))
        if ($directory) { return $directory }
        return Resolve-PathExpression $Node.ElseClause.Statements[0] $Values
    }

    if ($Node -isnot [PipelineAst] -or $Node.PipelineElements.Count -ne 1) { return }
    $command = $Node.PipelineElements[0]
    if ($command -is [CommandExpressionAst]) { return Resolve-PathExpression $command $Values }
    if ($command -isnot [CommandAst] -or $command.GetCommandName() -ne 'Join-Path' -or
        $command.CommandElements.Count -ne 3) { return }

    $parent = Resolve-PathExpression $command.CommandElements[1] $Values
    $child = Resolve-PathExpression $command.CommandElements[2] $Values
    if ($parent -and $child -and -not [IO.Path]::IsPathRooted($child))
    {
        return [IO.Path]::Combine($parent, $child)
    }
}

function Find-TranscriptPath
{
    param([string]$File)

    $errors = $null
    $ast = [Parser]::ParseFile($File, [ref]$null, [ref]$errors)
    if ($errors) { throw "Cannot parse $File. Supply the log file with -Path." }

    # Track only simple, top-level assignments. Never evaluate script text.
    $values = @{ PSScriptRoot = [IO.Path]::GetDirectoryName($File) }
    $found = $null
    foreach ($statement in $ast.EndBlock.Statements)
    {
        $expression = $statement
        if ($statement -is [AssignmentStatementAst])
        {
            $expression = $statement.Right
            if ($statement.Left -is [VariableExpressionAst])
            {
                $name = $statement.Left.VariablePath.UserPath
                $values[$name] = if ($statement.Operator -eq 'Equals') {
                    Resolve-PathExpression $expression $values
                }
            }
        }
        if ($expression -isnot [PipelineAst]) { continue }
        $command = $expression.PipelineElements[0]
        if ($command -isnot [CommandAst] -or $command.GetCommandName() -ne 'Start-Transcript') { continue }
        if ($found) { throw 'Multiple transcripts found. Select a log with -Path.' }
        $parts = $command.CommandElements
        for ($i = 1; $i -lt $parts.Count; $i++)
        {
            if ($parts[$i] -is [CommandParameterAst] -and $parts[$i].ParameterName -in 'Path','LiteralPath')
            {
                $argument = $parts[$i].Argument ?? $parts[$i + 1]
                $found = Resolve-PathExpression $argument $values
                break
            }
        }
        if (-not $found) { throw 'Cannot resolve the transcript path. Supply the log file with -Path.' }
    }
    return $found
}

if (-not $Path -and [IO.Path]::IsPathFullyQualified($ScriptPath))
{
    $Path = Find-TranscriptPath $ScriptPath
}
if (-not $Path -or -not [IO.Path]::IsPathFullyQualified($Path))
{
    throw 'No absolute transcript path found. Supply the log file with -Path.'
}
$Path = [IO.Path]::GetFullPath($Path)
Get-Content -LiteralPath $Path -Tail $Tail | ForEach-Object {
    [pscustomobject]@{ Path = $Path; Line = $_ }
}
