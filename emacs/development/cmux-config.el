;; CMUX-CONFIG: one Emacs server per cmux workspace, and Claude Code's IDE
;; protocol through monet.
;;
;; Inside cmux the server is named cmux-<CMUX_WORKSPACE_ID>, so `e path:line`
;; (bin/e in the dotfiles repo) and cmux's Cmd-click open files in the Emacs of
;; the workspace they come from. Outside cmux it is the default "server".
;;
;; monet: opening a project file starts an IDE server for that project. Run /ide
;; in a Claude Code pane next to this Emacs and pick "Emacs (<project>)". Claude
;; can then open files, show diffs here (y accept, q reject) and read the
;; selection and diagnostics. C-c m m mentions the region, C-c m l lists sessions.
;;
;; Moving between panes is cmux's job, not Emacs's: Opt-Cmd-arrows move,
;; Cmd-[ goes back, Cmd-' toggles the last two panes.

(require 'server)

(unless (daemonp)
  (let ((ws (getenv "CMUX_WORKSPACE_ID")))
    (setq server-name (if (and ws (not (string-empty-p ws)))
                          (concat "cmux-" ws)
                        "server"))))

(unless (or noninteractive (daemonp) (server-running-p server-name))
  (server-start))

(use-package websocket)

(use-package monet
  :vc (:url "https://github.com/stevemolitor/monet"
       :rev "ee2e35557e8ae07de842c435486f7c152f3750e0")
  :config
  (setq monet-diff-tool #'monet-ediff-tool
        monet-diff-cleanup-tool #'monet-ediff-cleanup-tool)
  (monet-mode 1))

;; ediff in one frame: a terminal has no second frame for the control panel.
(setq ediff-window-setup-function #'ediff-setup-windows-plain)

(defun my/monet-ensure-session ()
  "Start a monet IDE server for this file's project unless one is running."
  (when (and (not noninteractive) buffer-file-name (project-current))
    (let ((dir (cdr (monet--get-session-context)))
          (running nil))
      (maphash (lambda (_key session)
                 (when (equal (monet--session-directory session) dir)
                   (setq running t)))
               monet--sessions)
      (unless running
        (monet-start-server)))))

(add-hook 'find-file-hook #'my/monet-ensure-session)

(provide 'cmux-config)
