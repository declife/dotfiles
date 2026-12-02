;; -*- lexical-binding: t; -*-

;; [[file:init.org::*Early Init][Early Init:2]]
(setq gc-cons-threshold most-positive-fixnum)
(add-hook 'emacs-startup-hook
          (lambda ()
            (setq gc-cons-threshold (* 32 1024 1024)
                  gc-cons-percentage 0.1)))

(tool-bar-mode -1)                     ;; Disable the toolbar
(menu-bar-mode -1)                     ;; Disable the menu bar
(tab-bar-mode -1)                      ;; Disable the tab bar
(scroll-bar-mode -1)                   ;; Disable the scroll bar

(setq frame-resize-pixelwise t)
;;(setq frame-inhibit-implied-resize t)
;; Early Init:2 ends here
