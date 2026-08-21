;; -*- lexical-binding: t; -*-

(setq gc-cons-threshold most-positive-fixnum)
(add-hook 'emacs-startup-hook
          (lambda ()
            (setq gc-cons-threshold (* 32 1024 1024)
                  gc-cons-percentage 0.1)))

(tool-bar-mode -1)                     ;; Disable the toolbar
(menu-bar-mode -1)                     ;; Disable the menu bar
(scroll-bar-mode -1)                   ;; Disable the scroll bar

(setq frame-resize-pixelwise t)
;;(setq frame-inhibit-implied-resize t)
