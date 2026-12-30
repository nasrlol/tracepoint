# Independent crash watchers

- Given an attachment, `watch crash` installs one non-stopping StackTrace write
  breakpoint in runspace 1. Detaching leaves it installed until process exit
  or `unwatch crash`. Repeating the request does not duplicate it.
- `watch crash vm01:944,vm02:944` uses each server's existing SSH session and
  short-lived process pipes. A failure on one target leaves the others and
  the interactive attachment alone. Local names and PIDs also work.
- Explicit remote targets require an open session and Debug enabled. The
  current attachment has already passed these checks. Support -WhatIf.
- `crashes vm01` reads snapshots from that account's ~/.local/state/trace/crashes.
  Without a server, read locally. Reconnecting does not require the target PID
  to still exist. Keep up to eight snapshots per process instance.
- For Invoke-Crash, look for line 12 and teller = 5. Capture only numeric and
  boolean variables, frame locations and error metadata. Exclude raw messages,
  strings, credentials and object graphs. Use owner-only JSON files on Unix.
- These are error snapshots. Caught errors and unwinding can also trigger
  StackTrace writes. Exit classification, durable replay and retention across
  process instances remain separate M3 work.
