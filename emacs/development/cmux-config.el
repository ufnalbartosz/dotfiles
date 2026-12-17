;; CMUX-CONFIG: one Emacs server per cmux workspace, and Claude Code's IDE
;; protocol through monet.
;;
;; Inside cmux the server is named cmux-<workspace id>, so `e path:line`
;; (bin/e in the dotfiles repo) opens files in the Emacs of
;; the workspace it runs in. Outside cmux it is the default "server".
;;
;; monet: opening a project file starts an IDE server for that project. Run /ide
;; in a Claude Code pane next to this Emacs and pick "Emacs (<project>)". Claude
;; can then open files, show diffs here (y accept, q reject) and read the
;; selection and diagnostics. C-c m m mentions the region, C-c m l lists sessions.
;;
;; Moving between panes is cmux's job, not Emacs's: Opt-Cmd-arrows (or Ctrl-Cmd-H/J/K/L)
;; move, Opt-Cmd-, goes back, Ctrl-Cmd-1..9 jumps to pane N.

(require 'server)

(defun my/cmux-workspace ()
  "Return the id of the cmux workspace this Emacs runs in, or nil.
cmux 2 names it in `cmux --json identify'; cmux 1 exports CMUX_WORKSPACE_ID."
  (or (let ((cli (getenv "CMUX_TUI_CLI")))
        (when (and cli (getenv "CMUX_TUI_TERMINAL_ID"))
          (ignore-errors
            (let* ((json (with-output-to-string
                           (call-process cli nil standard-output nil "--json" "identify")))
                   (caller (gethash "caller" (json-parse-string json)))
                   (ws (and (hash-table-p caller) (gethash "workspace" caller))))
              (and (stringp ws) ws)))))
      (let ((ws (getenv "CMUX_WORKSPACE_ID")))
        (and ws (not (string-empty-p ws)) ws))))

(unless (daemonp)
  (let ((ws (my/cmux-workspace)))
    (setq server-name (if ws (concat "cmux-" ws) "server"))))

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
  "Start a monet IDE server for this file's project unless one is running.
Does nothing when monet is not installed (an offline first start, or GitHub
blocked); any monet error is shown as a message and never stops the file opening."
  (when (and (not noninteractive) buffer-file-name
             (fboundp 'monet-start-server) (fboundp 'monet--get-session-context)
             (boundp 'monet--sessions) (project-current))
    (with-demoted-errors "monet: %S"
      (let ((dir (cdr (monet--get-session-context)))
            (running nil))
        (maphash (lambda (_key session)
                   (when (equal (monet--session-directory session) dir)
                     (setq running t)))
                 monet--sessions)
        (unless running
          (monet-start-server))))))

(add-hook 'find-file-hook #'my/monet-ensure-session)

(provide 'cmux-config)
