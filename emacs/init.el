;; M-x `describe-key`: and type the key combination then Emacs will then show the command that key press is bound to.
;; M-x `describe-bindings`: to see a list of ALL keybindings that's active for your current buffer

;; Emacs 30+ required
(when (< emacs-major-version 30)
  (error "This config requires Emacs 30 or newer"))

(defalias 'yes-or-no-p 'y-or-n-p)
(setq warning-minimum-level :emergency)

;; --- Package management (replaces Cask/Pallet) ---
(require 'package)
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://melpa.org/packages/")))
(package-initialize)

(require 'use-package)
(setq use-package-always-ensure t)

;; Refresh the archive index once, before the first install of a session, so a
;; stale index never points at a package version that is gone.
(defvar my/package-index-refreshed nil)
(advice-add 'package-install :before
            (lambda (&rest _)
              (unless my/package-index-refreshed
                (setq my/package-index-refreshed t)
                (package-refresh-contents))))

;; --- GC & startup ---
(setq gc-cons-threshold 100000000)
(setq inhibit-startup-message t)

;; --- Load paths ---
(dolist (dir '("custom" "functions" "development" "modes"))
  (add-to-list 'load-path (expand-file-name dir user-emacs-directory)))

;; --- Custom subsystem configs ---
(require 'setup-completion)
(require 'setup-editing)
(require 'setup-faces-and-ui)
(require 'setup-files)

(windmove-default-keybindings)

;; --- In-buffer completion: Corfu + Cape ---
(use-package corfu
  :init
  (global-corfu-mode)
  :config
  (setq corfu-auto t
        corfu-auto-delay 0.2
        corfu-auto-prefix 2
        corfu-cycle t
        corfu-preselect 'prompt))

(use-package cape
  :init
  (add-hook 'completion-at-point-functions #'cape-dabbrev)
  (add-hook 'completion-at-point-functions #'cape-file))

;; --- Project management (built-in project.el, C-x p prefix) ---
;; No extra package needed — project.el is built-in to Emacs 30.
;; C-x p f  — find file in project
;; C-x p p  — switch project
;; C-x p b  — switch buffer in project

;; --- Org-mode ---
(use-package org
  :ensure nil
  :bind (("C-c l" . org-store-link)
         ("C-c a" . org-agenda))
  :config
  (setq org-log-done t)
  (setq org-agenda-files (list "~/org/work.org"
                               "~/org/school.org"
                               "~/org/home.org")))

;; --- Magit ---
(use-package magit
  :bind ("C-c g" . magit-status))

;; --- File explorer: Treemacs ---
(use-package treemacs
  :bind ("C-c e" . treemacs)
  :config
  (treemacs-follow-mode t)
  (treemacs-filewatch-mode t))

(use-package treemacs-magit
  :after (treemacs magit))

;; --- Languages: eglot for every language with a server, tree-sitter, navigation ---
(require 'lsp-config)
(require 'python-config)

;; --- cmux: one server per workspace, Claude Code IDE protocol (monet) ---
(require 'cmux-config)

;; --- Scroll bars ---
(defun my-disable-scroll-bars (frame)
  (modify-frame-parameters frame
                           '((vertical-scroll-bars . nil)
                             (horizaontal-scroll-bars . nil))))
(add-hook 'after-make-frame-functions 'my-disable-scroll-bars)

;; --- Terminal: vterm (native speed) ---
;; Requires: brew install cmake (one-time, for native module compile)
(use-package vterm
  :bind ("C-c t" . vterm)
  :config
  (setq vterm-timer-delay 0.01))

;; --- TTCN-3 ---
(require 'ttcn3)

;; --- Misc ---
(defun revert-buffer-no-confirm ()
  "Revert buffer without confirmation."
  (interactive)
  (revert-buffer :ignore-auto :noconfirm))
(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(package-selected-packages nil))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )
