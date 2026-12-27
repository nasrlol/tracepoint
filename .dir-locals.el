;;; Directory-local settings for Emacs.
((nil . ((indent-tabs-mode . nil)
         (fill-column . 100)
         (compile-command . "cd \"$(git rev-parse --show-toplevel)\" && NO_COLOR=1 pwsh -NoProfile -File build.ps1")))
 (powershell-mode . ((powershell-indent-level . 4))))
