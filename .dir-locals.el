;;; Directory-local settings for Emacs.
((nil . ((indent-tabs-mode . nil)
         (fill-column . 100)
         (compile-command . "cd \"$(git rev-parse --show-toplevel)\" && NO_COLOR=1 pwsh -NoProfile -File build.ps1")))
 (powershell-mode
  . ((powershell-indent-level . 4)
     (eval . (progn
               (use-local-map (copy-keymap (current-local-map)))
               (keymap-local-set
                "C-c h"
                (lambda ()
                  "Toggle PowerShell .SYNOPSIS help blocks in this buffer."
                  (interactive)
                  (save-excursion
                    (let ((case-fold-search t))
                      (goto-char (point-min))
                      (while (re-search-forward "^[ \t]*<#[ \t\r\n]*\\.SYNOPSIS\\_>" nil t)
                        (let ((start (match-end 0)))
                          (when (search-forward "#>" nil t)
                            (if (get-char-property start 'trace-help)
                                (remove-overlays start (point) 'trace-help t)
                              (let ((fold (make-overlay start (point))))
                                (overlay-put fold 'trace-help t)
                                (overlay-put fold 'display " ... #>")
                                (overlay-put fold 'isearch-open-invisible #'delete-overlay)
                                (overlay-put fold 'evaporate t)))))))))))))))
