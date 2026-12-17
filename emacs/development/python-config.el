;; PYTHON CONFIG: tree-sitter mode, ruff formatting, rainbow delimiters.
;;
;; eglot starts from lsp-config.el. Its default server list picks basedpyright
;; when installed (`uv tool install basedpyright`; adds inlay hints and type
;; hierarchy), else pyright. ruff formats; it is not used for navigation.

;; --- Tree-sitter for Python ---
;; Remap python-mode to python-ts-mode when tree-sitter grammar is available
(when (treesit-language-available-p 'python)
  (add-to-list 'major-mode-remap-alist '(python-mode . python-ts-mode)))

;; --- Apheleia (async formatting with ruff) ---
(use-package apheleia
  :hook ((python-mode . apheleia-mode)
         (python-ts-mode . apheleia-mode))
  :config
  (setf (alist-get 'ruff-format apheleia-formatters)
        '("ruff" "format" "--stdin-filename" filepath "-"))
  (setf (alist-get 'python-mode apheleia-mode-alist) 'ruff-format)
  (setf (alist-get 'python-ts-mode apheleia-mode-alist) 'ruff-format))

;; --- Rainbow delimiters ---
(use-package rainbow-delimiters
  :hook ((python-mode . rainbow-delimiters-mode)
         (python-ts-mode . rainbow-delimiters-mode)))

(provide 'python-config)
