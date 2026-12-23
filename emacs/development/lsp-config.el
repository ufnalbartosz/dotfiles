;; LSP-CONFIG: eglot for every language that has a server on PATH, tree-sitter
;; grammars, and consult-based navigation.
;;
;; Servers (`install.sh --editor` installs the missing ones it can):
;;   Python      ty (else basedpyright, pyright)   TypeScript/JS  typescript-language-server
;;   Shell       bash-language-server          C/C++          clangd
;;
;; Keys: M-. definition, M-? references, M-, back, C-h . docs at point,
;;       C-c c s workspace symbols, C-c c i symbols in this file,
;;       C-c c r rename, C-c c a code actions, C-c c f format.

(require 'eglot)

;; ty first: eglot's own list puts it after basedpyright and pyright.
(add-to-list 'eglot-server-programs
             `((python-mode python-ts-mode)
               . ,(eglot-alternatives
                   '(("ty" "server")
                     ("basedpyright-langserver" "--stdio")
                     ("pyright-langserver" "--stdio")))))

(defun my/eglot-server-available-p ()
  "Return non-nil when a language server for this buffer's mode is installed.
`eglot--guess-contact' names a program even when none is on `exec-path' (and for
modes eglot has no server for), so check that the program exists."
  (when buffer-file-name
    (let* ((guess (ignore-errors (eglot--guess-contact)))
           (contact (nth 3 guess))
           (program (and (consp contact) (stringp (car contact)) (car contact))))
      (and program (executable-find program)))))

(defun my/eglot-ensure-if-available ()
  "Start eglot in this file's buffer when a server for its mode is installed."
  (when (my/eglot-server-available-p)
    (eglot-ensure)))

(dolist (hook '(prog-mode-hook yaml-ts-mode-hook))
  (add-hook hook #'my/eglot-ensure-if-available))

(setq eglot-autoshutdown t
      eglot-extend-to-xref t)

(define-key eglot-mode-map (kbd "C-c c r") #'eglot-rename)
(define-key eglot-mode-map (kbd "C-c c a") #'eglot-code-actions)
(define-key eglot-mode-map (kbd "C-c c f") #'eglot-format-buffer)

;; Tree-sitter grammars, built on first use when a C compiler is available. Emacs 31
;; does this itself; Emacs 30 needs the treesit-auto package. The 31 options need
;; `setopt': `setq' would not run the setter that turns the modes on.
(if (>= emacs-major-version 31)
    (when (executable-find "cc")
      (require 'treesit)
      (setopt treesit-auto-install-grammar 'always
              treesit-enabled-modes t))
  (use-package treesit-auto
    :custom
    (treesit-auto-install (and (executable-find "cc") t))
    :config
    (treesit-auto-add-to-auto-mode-alist 'all)
    (global-treesit-auto-mode)))

;; Definition and reference lists in the minibuffer, with preview.
(with-eval-after-load 'consult
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref))
(global-set-key (kbd "C-c c i") #'consult-imenu)

(use-package consult-eglot
  :after (consult eglot)
  :bind (:map eglot-mode-map ("C-c c s" . consult-eglot-symbols)))

;; Where am I: file > class > function in the header line.
(use-package breadcrumb
  :hook (eglot-managed-mode . breadcrumb-local-mode))

;; Terminal Emacs (cmux split): mouse clicks and scrolling.
(unless (display-graphic-p)
  (xterm-mouse-mode 1))

;; Completion popups in a terminal: Emacs 31 draws Corfu's child frames itself;
;; older versions need corfu-terminal.
(when (< emacs-major-version 31)
  (use-package corfu-terminal
    :after corfu
    :config
    (unless (display-graphic-p)
      (corfu-terminal-mode 1))))

(provide 'lsp-config)
