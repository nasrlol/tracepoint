function Get-TraceHostLog
{
    # Self-contained so Invoke-Command can send it to an unmodified PowerShell host.
    param([string]$ScriptPath, [string]$Path, [int]$Tail = 20)
    $ErrorActionPreference = 'Stop'

    function Resolve-PathExpression
    {
        param($Node, $Values)

        if ($Node -is [System.Management.Automation.Language.StringConstantExpressionAst]) { return $Node.Value }
        if ($Node -is [System.Management.Automation.Language.VariableExpressionAst]) { return $Values[$Node.VariablePath.UserPath] }
        if ($Node -is [System.Management.Automation.Language.CommandExpressionAst]) { return Resolve-PathExpression $Node.Expression $Values }

        # A directory selected by "if ($env:DIR) { $env:DIR } else { ... }".
        if ($Node -is [System.Management.Automation.Language.IfStatementAst] -and $Node.Clauses.Count -eq 1)
        {
            $clause = $Node.Clauses[0]
            if ($clause.Item1 -isnot [System.Management.Automation.Language.PipelineAst] -or $clause.Item2.Statements.Count -ne 1 -or $Node.ElseClause.Statements.Count -ne 1)
            {
                return
            }

            $test = $clause.Item1.GetPureExpression()
            $branch = $clause.Item2.Statements[0]
            if ($test -isnot [System.Management.Automation.Language.VariableExpressionAst] -or $test.VariablePath.UserPath -notlike 'env:*' -or
                $branch -isnot [System.Management.Automation.Language.PipelineAst] -or $branch.GetPureExpression() -isnot [System.Management.Automation.Language.VariableExpressionAst] -or
                $branch.GetPureExpression().VariablePath.UserPath -cne $test.VariablePath.UserPath) { return }
            $directory = [Environment]::GetEnvironmentVariable($test.VariablePath.UserPath.Substring(4))
            if ($directory) { return $directory }
            return Resolve-PathExpression $Node.ElseClause.Statements[0] $Values
        }

        if ($Node -isnot [System.Management.Automation.Language.PipelineAst] -or $Node.PipelineElements.Count -ne 1) { return }
        $command = $Node.PipelineElements[0]
        if ($command -is [System.Management.Automation.Language.CommandExpressionAst]) { return Resolve-PathExpression $command $Values }
        if ($command -isnot [System.Management.Automation.Language.CommandAst] -or $command.GetCommandName() -ne 'Join-Path' -or
            $command.CommandElements.Count -ne 3) { return }

        $parent = Resolve-PathExpression $command.CommandElements[1] $Values
        $child = Resolve-PathExpression $command.CommandElements[2] $Values
        if ($parent -and $child -and -not [IO.Path]::IsPathRooted($child))
        {
            return [IO.Path]::Combine($parent, $child)
        }
    }

    function Find-FileOutput($Statement, $Values)
    {
        $outputs = $Statement.FindAll({
            param($node)
            $node -is [System.Management.Automation.Language.FileRedirectionAst] -or
                ($node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -in 'Add-Content','Set-Content','Out-File')
        }, $false)

        foreach ($output in $outputs) {
            if ($output -is [System.Management.Automation.Language.FileRedirectionAst]) {
                Resolve-PathExpression $output.Location $Values
                continue
            }

            Resolve-LogArgument $output $Values
        }
    }

    function Resolve-LogArgument($Command, $Values)
    {
        $parts = $Command.CommandElements
        for ($i = 1; $i -lt $parts.Count; $i++) {
            $part = $parts[$i]
            if ($part -isnot [System.Management.Automation.Language.CommandParameterAst]) { continue }
            if ($part.ParameterName -notin 'Path','LiteralPath','FilePath') { continue }
            $argument = $part.Argument ?? $parts[$i + 1]
            return Resolve-PathExpression $argument $Values
        }
    }

    function Find-LogPath
    {
        param([string]$File)

        $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($File, [ref]$null, [ref]$errors)
        if ($errors)
        {
            throw "Cannot parse $File. Supply the log file with -Path."
        }

        # Track only simple, top-level assignments. Never evaluate script text.
        $values = @{ PSScriptRoot = [IO.Path]::GetDirectoryName($File) }
        $files = @()
        $found = $null
        foreach ($statement in $ast.EndBlock.Statements)
        {
            $expression = $statement
            if ($statement -is [System.Management.Automation.Language.AssignmentStatementAst])
            {
                $expression = $statement.Right
                if ($statement.Left -is [System.Management.Automation.Language.VariableExpressionAst])
                {
                    $name = $statement.Left.VariablePath.UserPath

                    # A compound assignment invalidates the previously known path.
                    $values[$name] = if ($statement.Operator -eq 'Equals')
                    {
                        Resolve-PathExpression $expression $values
                    }
                }
            }

            foreach ($candidate in Find-FileOutput $statement $values) {
                if ($candidate -and [IO.Path]::IsPathFullyQualified($candidate)) {
                    $absolute = [IO.Path]::GetFullPath($candidate)
                    if ($absolute -cnotin $files) { $files += $absolute }
                }
            }

            if ($expression -isnot [System.Management.Automation.Language.PipelineAst])
            {
                continue
            }

            $command = $expression.PipelineElements[0]
            if ($command -isnot [System.Management.Automation.Language.CommandAst] -or $command.GetCommandName() -ne 'Start-Transcript')
            {
                continue
            }

            if ($found)
            {
                throw 'Multiple transcripts found. Select a log with -Path.'
            }

            $found = Resolve-LogArgument $command $values
            if (-not $found) { throw 'Cannot resolve the transcript path. Supply the log file with -Path.' }
        }
        if ($found) { return $found }
        return $files
    }

    $paths = if ($Path) {
        $Path
    } elseif ($ScriptPath -and [IO.Path]::IsPathFullyQualified($ScriptPath)) {
        Find-LogPath $ScriptPath
    }
    if (!$paths) { throw 'No log path found. Supply the log file with -Path.' }

    $readAny = $false
    foreach ($file in $paths) {
        if (![IO.Path]::IsPathFullyQualified($file)) {
            throw 'Supply an absolute log file with -Path.'
        }
        $file = [IO.Path]::GetFullPath($file)
        try {
            $lines = Get-Content -LiteralPath $file -Tail $Tail
            $readAny = $true
            foreach ($line in $lines) {
                [pscustomobject]@{ Path = $file; Line = $line }
            }
        } catch [System.Management.Automation.ItemNotFoundException] {
            # A rotating log can disappear between discovery and the read.
            if ($Path) { throw }
        }
    }
    if (!$readAny) { throw "No log files available: $($paths -join ', ')" }
}
