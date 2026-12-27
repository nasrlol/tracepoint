# Reading logs

- Given a local or remote target, `Get-TraceLog` reads the last 20 lines of its transcript in file order. `-Tail N` requests a different positive count. Each result includes Server, Id, Script, Path and Line.
- Discovery and log reads use the same session. A closed remote session produces an error for that target. The reader never retries on the client.
- Given an explicit absolute `-Path`, the reader uses that literal text file and skips script analysis. Without a target this reads a local file.
- Automatic discovery parses the script on disk. It supports a single top-level `Start-Transcript -Path` or `-LiteralPath`, literal paths, simple assignments, `$PSScriptRoot`, and two-argument `Join-Path`. It can resolve the fixture pattern that chooses an environment directory or a script-relative default. This assumes the reader shares that setting with the target.
- Use automatic discovery only on trusted scripts. If the file has changed, the environment differs or the path is dynamic, use `-Path`. Never execute script expressions to discover a log.
- The interactive client accepts `logs <pid-or-script> [tail]` for one running local target. It prints the lines without attaching a debugger.
