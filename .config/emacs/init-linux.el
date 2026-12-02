;; -*- lexical-binding: t; -*-

;; [[file:init.org::*启动引导][启动引导:1]]
;;package
(require 'package)
(setq package-archives '(("melpa" . "https://melpa.org/packages/")
                         ("gnu" . "https://elpa.gnu.org/packages/")))

(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(load custom-file 'noerror)

(when (cl-find-if-not #'package-installed-p package-selected-packages)
  (package-refresh-contents)
  (mapc #'package-install package-selected-packages))
;; 启动引导:1 ends here

;; [[file:init.org::*use-package: emacs（内置通用设置 + 字体 + minibuffer）][use-package: emacs（内置通用设置 + 字体 + minibuffer）:1]]
(use-package emacs
  :custom
  (show-trailing-whitespace t)
  (inhibit-startup-message t)          ;; Disable the startup message
  (column-number-mode t)               ;; Show colume numbers
  (indent-tabs-mode nil)
  (tab-width 4)
  ;; Enable context menu. `vertico-multiform-mode' adds a menu in the minibuffer
  ;; to switch display modes.
  (context-menu-mode t)
  ;; Support opening new minibuffers from inside existing minibuffers.
  (enable-recursive-minibuffers t)
  ;; Hide commands in M-x which do not work in the current mode.  Vertico
  ;; commands are hidden in normal buffers. This setting is useful beyond
  ;; Vertico.
  (read-extended-command-predicate #'command-completion-default-include-p)
  ;; Do not allow the cursor in the minibuffer prompt
  (minibuffer-prompt-properties
   '(read-only t cursor-intangible t face minibuffer-prompt))

  :bind
  (("C-x �" . shrink-window)) ;; shrink window

  :init
  (defvar my/font-family "Maple Mono NF CN")
  (defvar my/font-size 14)

  (defun my/setup-fonts (&rest _)
    (when (display-graphic-p)
      (let ((font (format "%s-%d" my/font-family my/font-size)))
        (set-face-attribute 'default nil :font font)
        (add-to-list 'default-frame-alist (cons 'font font))
        (dolist (face '(fixed-pitch fixed-pitch-serif variable-pitch))
          (set-face-attribute face nil :family my/font-family :height 1.0))
        (set-face-attribute 'bold   nil :family my/font-family :weight 'bold)
        (set-face-attribute 'italic nil :family my/font-family :slant 'italic))))

  :config
  (windmove-default-keybindings)       ;; windows move
  (my/setup-fonts)
  (advice-add 'load-theme :after #'my/setup-fonts))
;; use-package: emacs（内置通用设置 + 字体 + minibuffer）:1 ends here

;; [[file:init.org::*use-package: zenburn-theme][use-package: zenburn-theme:1]]
(use-package zenburn-theme
  :ensure t
  :config
  (load-theme 'zenburn t))
  ;;(load-theme 'solarized-light t)
;; use-package: zenburn-theme:1 ends here

;; [[file:init.org::*use-package: multiple-cursors][use-package: multiple-cursors:1]]
(use-package multiple-cursors
  :ensure t
  :bind (("C->"         . mc/mark-next-like-this)
         ("C-<"         . mc/mark-previous-like-this)
         ("C-x C-a"     . mc/mark-all-like-this)
         ("C-S-c C-S-c" . mc/edit-lines)))
;; use-package: multiple-cursors:1 ends here

;; [[file:init.org::*use-package: which-key][use-package: which-key:1]]
(use-package which-key
  :config
  (which-key-mode))
;; use-package: which-key:1 ends here

;; [[file:init.org::*use-package: ibuffer][use-package: ibuffer:1]]
(use-package ibuffer
  :bind ("C-x C-b" . ibuffer)) ;; Better buffer management
;; use-package: ibuffer:1 ends here

;; [[file:init.org::*use-package: display-line-numbers][use-package: display-line-numbers:1]]
(use-package display-line-numbers
  :config
  (global-display-line-numbers-mode t)) ;; Show line numbers
;; use-package: display-line-numbers:1 ends here

;; [[file:init.org::*use-package: isearch][use-package: isearch:1]]
(use-package isearch
  :custom
  (isearch-lazy-count t)
  (lazy-count-prefix-format nil)
  (lazy-count-suffix-format "   (%s/%s)"))
;; use-package: isearch:1 ends here

;; [[file:init.org::*use-package: compile][use-package: compile:1]]
(use-package compile
  :config
  (require 'ansi-color)
  (defun colorize-compilation-buffer ()
    (let ((inhibit-read-only t))
      (ansi-color-apply-on-region (point-min) (point-max))))
  (add-hook 'compilation-filter-hook 'colorize-compilation-buffer))
;; use-package: compile:1 ends here

;; [[file:init.org::*use-package: files（备份与自动保存）][use-package: files（备份与自动保存）:1]]
(use-package files
  :custom
  ;; Set up a file backup directory
  (backup-directory-alist
   `(("." . ,(expand-file-name "backups/" user-emacs-directory))))
  (backup-by-copying t)    ;; Avoid symlinks
  (version-control t)      ;; Use version numbers on backups
  (delete-old-versions t)  ;; Delete excess backups
  (kept-new-versions 20)
  (kept-old-versions 5)

  :init
  ;; Set up a file autosave directory
  (defvar my-auto-save-folder (expand-file-name "auto-save/" user-emacs-directory)); folder for auto-saves
  (setq auto-save-list-file-prefix (expand-file-name ".saves-" my-auto-save-folder)); set prefix for auto-saves
  (setq auto-save-file-name-transforms `((".*" ,my-auto-save-folder t))); location for all auto-save files
  (setq tramp-auto-save-directory my-auto-save-folder)); auto-save tramp files in local directory
;; use-package: files（备份与自动保存）:1 ends here

;; [[file:init.org::*use-package: window（display-buffer-alist）][use-package: window（display-buffer-alist）:1]]
(use-package window
  :custom
  (display-buffer-alist
   '(("\\*xref\\*" . ((display-buffer-at-bottom display-buffer-pop-up-window)))
     ("\\*grep\\*" . ((display-buffer-at-bottom display-buffer-pop-up-window)))
     ("\\*Org Agenda\\*" . ((display-buffer-at-bottom))))))
;; use-package: window（display-buffer-alist）:1 ends here

;; [[file:init.org::*use-package: vterm][use-package: vterm:1]]
(use-package vterm
  :bind ("C-c v" . my/vterm-new)
  :config
  ;; Create numbered vterm buffers easily
  (defun my/vterm-new ()
    "Create a new vterm buffer."
    (interactive)
    (let ((buffer-name (read-string "vterm buffer name: ")))
      (vterm (concat "*vterm-" buffer-name "*")))))
;; use-package: vterm:1 ends here

;; [[file:init.org::*use-package: desktop][use-package: desktop:1]]
(use-package desktop
  :custom
  (desktop-save t)                          ;; no ask when exit
  (desktop-restore-eager 5)                 ;; restore 5 buffer
  (desktop-lazy-idle-delay 1)               ;; load after delay 1s
  (desktop-lazy-verbose nil)                ;; not show lazy load info
  (desktop-auto-save-timeout 60)            ;; auto-save
  (desktop-load-locked-desktop 'check-pid)  ;;
  (desktop-buffers-not-to-save "^\\(TAGS\\|tags\\)$\\|\\*.*\\*$")

  :config
  ;; don't save/restore UI elements; let early-init.el decide
  (with-eval-after-load 'frameset
    (dolist (param '(menu-bar-lines tool-bar-lines tab-bar-lines vertical-scroll-bars))
      (add-to-list 'frameset-filter-alist (cons param :never))))
  ;; restart with saved buffer
  (desktop-save-mode 1)
  (dolist (mode '(dired-mode Info-mode fundamental-mode))
    (add-to-list 'desktop-modes-not-to-save mode)))
;; use-package: desktop:1 ends here

;; [[file:init.org::*use-package: ghostel][use-package: ghostel:1]]
(use-package ghostel
  :ensure t)
;; use-package: ghostel:1 ends here

;; [[file:init.org::*use-package: org][use-package: org:1]]
(use-package org
  :bind (("C-c a" . org-agenda))
  :config
  ;; org-tempo
  (require 'org-tempo)

  ;; src block templates
  (add-to-list 'org-structure-template-alist '("el" . "src emacs-lisp"))
  (add-to-list 'org-structure-template-alist '("cpp" . "src cpp"))
  (add-to-list 'org-structure-template-alist '("p" . "src python"))
  (add-to-list 'org-structure-template-alist '("sh" . "src sh"))

  ;; babel
  (setq org-babel-python-command "python3")
  (org-babel-do-load-languages
   'org-babel-load-languages
   '((python . t)
     (C      . t)
     (shell  . t)))

  ;; org-mode hooks
  (add-hook 'org-mode-hook
            (lambda ()
              ;; disable pairing of < and >
              (modify-syntax-entry ?< ".")
              (modify-syntax-entry ?> ".")

              ;; prettify checkboxes
              (push '("[ ]" . "☐") prettify-symbols-alist)
              (push '("[X]" . "☑") prettify-symbols-alist)
              (push '("[-]" . "❍") prettify-symbols-alist)
              (prettify-symbols-mode 1))))
;; use-package: org:1 ends here

;; [[file:init.org::*use-package: python][use-package: python:1]]
(use-package python
  :custom
  (major-mode-remap-alist '((python-mode . python-ts-mode)))
  (python-shell-interpreter "python3"))
;; use-package: python:1 ends here

;; [[file:init.org::*use-package: cc-mode（C++ IDE）][use-package: cc-mode（C++ IDE）:1]]
(use-package cc-mode
  :bind
  (("C-c o" . ff-find-other-file)
   ("C-c r" . (lambda () (interactive) (revert-buffer nil t))))
  :config
  (defun chromium-c++-mode-hook ()
    (setq c-basic-offset 2)     ;; indentation width
    (setq indent-tabs-mode nil) ;;
    (c-set-offset 'case-label 2);; indent case labels by 2 spaces
    (c-set-offset 'innamespace 0))
  (add-hook 'c++-mode-hook 'chromium-c++-mode-hook))
;; use-package: cc-mode（C++ IDE）:1 ends here

;; [[file:init.org::*use-package: ediff][use-package: ediff:1]]
(use-package ediff
  :custom
  (ediff-split-window-function #'split-window-horizontally)
  (ediff-merge-split-window-function #'split-window-horizontally))
;; use-package: ediff:1 ends here

;; [[file:init.org::*use-package: magit][use-package: magit:1]]
;;; magit mode
;(global-auto-revert-mode 1)
(use-package magit
  ;; :bind
  ;; (("C-c d" . my/magit-dotfiles-enable)
  ;;  ("C-c q" . my/magit-dotfiles-disable))

  :config
  ;; (setq magit-ediff-dwim-show-on-hunks nil)
  ;; close corfu mode
  (add-hook 'git-commit-mode-hook (lambda () (corfu-mode -1)))
  ;; Magit dotfiles
  (defvar my/magit-dotfiles-git-dir
    (concat "--git-dir=" (expand-file-name "~/.dotfiles")))

  (defvar my/magit-dotfiles-work-tree
    (concat "--work-tree=" (expand-file-name "~")))

  (defun magit-dotfiles-enable ()
    (interactive)
    (add-to-list 'magit-git-global-arguments
                 my/magit-dotfiles-git-dir
                 t)
    (add-to-list 'magit-git-global-arguments
                 my/magit-dotfiles-work-tree
                 t)
    (magit-status))

  (defun magit-dotfiles-disable ()
    (interactive)
    (setq magit-git-global-arguments
          (delete my/magit-dotfiles-git-dir
                  (delete my/magit-dotfiles-work-tree
                          magit-git-global-arguments)))))
;; use-package: magit:1 ends here

;; [[file:init.org::*use-package: corfu][use-package: corfu:1]]
(use-package corfu
  :init
  (global-corfu-mode)
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 1))
;; use-package: corfu:1 ends here

;; [[file:init.org::*use-package: cape][use-package: cape:1]]
(use-package cape
  :init
  ;; (add-to-list 'completion-at-point-functions #'cape-dabbrev)
  ;; (add-to-list 'completion-at-point-functions #'cape-file)
  )
;; use-package: cape:1 ends here

;; [[file:init.org::*use-package: vertico][use-package: vertico:1]]
;;; minibuffer and search(find/grep)
;; Enable Vertico.
(use-package vertico
  :init
  (vertico-mode)
  :custom
  (vertico-scroll-margin 0) ;; Different scroll margin
  (vertico-count 20) ;; Show more candidates
  (vertico-count-format '("[%2s] " . "%s/%s"))
  (vertico-resize t) ;; Grow and shrink the Vertico minibuffer
  (vertico-group-format "%s")
  ;; (vertico-cycle t) ;; Enable cycling for `vertico-next/previous'
  :config
  (set-face-attribute 'vertico-group-title nil
                      :underline t
                      :weight 'normal
                      :background nil)
  (with-eval-after-load 'zenburn-theme
    (set-face-attribute 'vertico-current nil
                        :background "#5e5e5c"
                        :extend t
                        :box '(:line-width -1 :color "#888888")
                        :underline nil)))
;; use-package: vertico:1 ends here

;; [[file:init.org::*use-package: marginalia][use-package: marginalia:1]]
;; marginalia file information
(use-package marginalia
  :ensure t
  :config
  (marginalia-mode 1))

;; Persist history over Emacs restarts. Vertico sorts by history position.
;; (use-package savehist
;;   :init
;;   (savehist-mode))
;; use-package: marginalia:1 ends here

;; [[file:init.org::*use-package: orderless][use-package: orderless:1]]
;; Optionally use the `orderless' completion style.
(use-package orderless
  :custom
  ;; Configure a custom style dispatcher (see the Consult wiki)
  ;; (orderless-style-dispatchers '(+orderless-consult-dispatch orderless-affix-dispatch))
  ;; (orderless-component-separator #'orderless-escapable-split-on-space)
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  (completion-category-overrides '((file (styles partial-completion)))))
;; use-package: orderless:1 ends here

;; [[file:init.org::*use-package: consult][use-package: consult:1]]
;; consult
(use-package consult
  :ensure t
  :bind
  (;; shortcut
;;   ("C-s" . consult-line)             ;; search in current buffer
   ("C-M-l" . consult-imenu)          ;; jump to function markup
   ("M-y" . consult-yank-pop)         ;; key-ring
   ("C-c h" . consult-history)        ;; minibuffer history
   ("C-c m" . consult-mode-command)   ;; command list of current major-mode
   ("C-c f" . consult-fd)             ;; fd
   ("C-c g" . consult-ripgrep)        ;; ripgrep
   ("C-c b" . consult-buffer)        ;; consult-buffer
   )
  :hook
  (completion-list-mode . consult-preview-at-point-mode) ;; preview support
  :init
  ;; obtain project root
  (setq consult-project-root-function
        (lambda ()
          (when-let* (project (project-current))
            (car (project-roots project)))))
  :custom
  (consult-preview-key "C-<return>") ;; preview manually M-.
  :config
  (set-face-attribute 'consult-file nil
                      :foreground (face-attribute 'font-lock-constant-face :foreground)
                      :weight 'normal)
  (set-face-attribute 'consult-line-number nil
                      :foreground (face-attribute 'warning :foreground)
                      :weight 'normal))
;; use-package: consult:1 ends here

;; [[file:init.org::*use-package: gt][use-package: gt:1]]
;;; translate
(use-package gt
  :ensure t
  :bind ("C-c t" . gt-translate)
  :custom (gt-polyglot-p t)
  :config
  (setq gt-default-translator
        (gt-translator
         :taker   (gt-taker :langs '(en zh ja))
         :engines (list (gt-google-engine))
         :render  (gt-buffer-render :dislike-header t))))
;; use-package: gt:1 ends here

;; [[file:init.org::*use-package: doom-modeline][use-package: doom-modeline:1]]
;;; doom modeline
(use-package doom-modeline
  :ensure t
  :hook (after-init . doom-modeline-mode)
  :custom
  (doom-modeline-vcs-max-length 20)
  ;(doom-modeline-minor-modes t)
  ;(doom-modeline-buffer-file-name-style 'relative-from-project)
  (doom-modeline-buffer-file-name-style 'truncate-from-project)
  (doom-modeline-buffer-encoding t)
  :config
  ;; set time clock
  (setq display-time-format "%H:%M:%S, %a %m/%d"
        display-time-interval 1
        display-time-default-load-average nil)
  (display-time-mode 1))
;; use-package: doom-modeline:1 ends here

;; [[file:init.org::*use-package: slime][use-package: slime:1]]
;;; lisp
;; slime
(use-package slime
  :ensure t
  :commands (slime slime-mode)
  :mode ("\\.cl\\'" . lisp-mode)
  :init
  (setq inferior-lisp-program "sbcl")
  :config
  (slime-setup '(slime-fancy
                 slime-quicklisp
                 slime-asdf
                 slime-mrepl)))

;;; end of init
;; use-package: slime:1 ends here

;; [[file:init.org::*use-package: agent-shell][use-package: agent-shell:1]]
(use-package agent-shell
  :custom
  (agent-shell-openai-codex-acp-command
   '("~/.local/npm/bin/codex-acp")))
;; use-package: agent-shell:1 ends here
