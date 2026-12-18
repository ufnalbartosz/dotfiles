;;; preview-config.el --- Markdown and HTML: modes and a live preview in cmux -*- lexical-binding: t; -*-

;; C-c v in a Markdown or HTML buffer saves it and shows it rendered in a
;; cmux page in the pane to the right of Emacs: GitHub-style Markdown with
;; highlighted code, tables and diagrams; HTML in cmux's browser. Each later
;; save refreshes that page, until you close it. Focus stays in Emacs.
;; The work is done by bin/cmux-preview (~/.local/bin/cmux-preview).
;;
;; Outside cmux, C-c v opens the file in the default browser (HTML) or in
;; markdown-mode's own preview (needs a `markdown' command such as pandoc).

(use-package markdown-mode
  ;; use-package puts each :mode entry first in auto-mode-alist, so the most
  ;; specific one goes last.
  :mode (("\\.md\\'" . markdown-mode)
         ("\\.markdown\\'" . markdown-mode)
         ("README\\.md\\'" . gfm-mode))
  :custom
  (markdown-fontify-code-blocks-natively t)
  (markdown-italic-underscore t)
  :bind (:map markdown-mode-map ("C-c v" . my/preview)))

(defun my/preview--cmux-p ()
  "Non-nil when this Emacs runs in a cmux terminal."
  (getenv "CMUX_TUI_TERMINAL_ID"))

(defun my/preview--helper ()
  "The cmux-preview script: on PATH, else in ~/.local/bin."
  (or (executable-find "cmux-preview")
      (expand-file-name "~/.local/bin/cmux-preview")))

(defun my/preview--run (&rest args)
  "Run cmux-preview with ARGS. Return (EXIT-STATUS . OUTPUT)."
  (with-temp-buffer
    (let ((status (apply #'call-process (my/preview--helper) nil t nil args)))
      (cons status (string-trim (buffer-string))))))

(defun my/preview--refresh ()
  "After a save: refresh this file's cmux page; forget it once it is closed."
  (when buffer-file-name
    (let ((result (my/preview--run "--refresh" buffer-file-name)))
      (unless (eq (car result) 0)
        (remove-hook 'after-save-hook #'my/preview--refresh t)
        (unless (eq (car result) 3)
          (message "cmux-preview: %s" (cdr result)))))))

(defun my/preview ()
  "Save this buffer and show its file rendered beside Emacs.
In cmux the page opens in the pane to the right and refreshes on each save."
  (interactive)
  (unless buffer-file-name
    (user-error "This buffer has no file"))
  (save-buffer)
  (cond
   ((my/preview--cmux-p)
    (let ((result (my/preview--run buffer-file-name)))
      (unless (eq (car result) 0)
        (user-error "cmux-preview: %s" (cdr result)))
      (add-hook 'after-save-hook #'my/preview--refresh nil t)
      (message "Preview beside Emacs; it refreshes on save")))
   ((derived-mode-p 'markdown-mode) (markdown-preview))
   (t (browse-url-of-file buffer-file-name))))

(with-eval-after-load 'mhtml-mode
  (keymap-set mhtml-mode-map "C-c v" #'my/preview))
(with-eval-after-load 'sgml-mode
  (keymap-set html-mode-map "C-c v" #'my/preview))

(provide 'preview-config)
;;; preview-config.el ends here
