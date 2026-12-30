# Reading logs

- Given a local or remote target, `Get-TraceLog` reads the last 20 lines of its transcript in file order. `-Tail N` requests a different positive count. Each result includes Server, Id, Script, Path and Line.
- Discovery and log reads use the same session. A closed remote session produces an error for that target. The reader never retries on the client.
- Given an explicit absolute `-Path`, the reader uses that literal text file and skips script analysis. Without a target this reads a local file.
- Automatic discovery parses the script on disk. It supports a single top-level `Start-Transcript -Path` or `-LiteralPath`, literal paths, simple assignments, `$PSScriptRoot`, and two-argument `Join-Path`. It can resolve the fixture pattern that chooses an environment directory or a script-relative default. This assumes the reader shares that setting with the target.
- Use automatic discovery only on trusted scripts. If the file has changed, the environment differs or the path is dynamic, use `-Path`. Never execute script expressions to discover a log.
- The client accepts `logs [server:]<pid-or-script> [tail]`. Without a server, search locally. With a server, search only that connected server. An unknown server, missing script or ambiguous name is an error. Read logs without attaching a debugger.
- Given a connected vm05 running Watch-DiskSpace, `logs vm05:Watch-DiskSpace 5` prints up to five transcript lines from vm05, even if another machine runs the same script.
- After a successful attach, `logs here [tail]` reads the current PID on the attached host using the same session. A failed attach preserves the selection. Detach, stop or replacing the remote connection clears it. Without an attachment, `logs here` reports an error.
- `logs this` aliases `logs here`. For Invoke-LogRotation, read the last N lines per distinct file (app.log and rotation.log) and label multiple files. A temporarily missing file during rotation does not hide the other log.
- Discover named paths for Add-Content, Set-Content and Out-File, and file redirections, including inside loops and branches. Resolve simple top-level assignments only. A transcript takes precedence.
- If log discovery fails, the prompt shows one warning with the host, script and reason. Keep the attachment so the next read can retry. A missing tail count still requests 20 lines per file.
- Get-TraceLog -Name accepts a script name or PID. Supply -Server for a remote
  lookup. The client uses this public command for both explicit addresses and
  the current script. Pipeline targets and literal -Path reads remain supported.
