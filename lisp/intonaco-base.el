;;; intonaco-base.el --- Basic settings and packages  -*- lexical-binding: t; -*-

;;; Commentary:
;; The base depends on no external package.  It decides where packages
;; come from and sets the editing habits: the same ones Primeagen keeps
;; in his set.lua (scrolloff 8, relative numbers, no swap files around).
;;
;; For beginners -- what reading this file teaches:
;;
;; - A "buffer-local" variable can have a different value in each buffer.
;;   `setq-default' sets its default value; `setq' in a buffer would
;;   change that buffer only.  `indent-tabs-mode' is one of these.
;; - A "minor mode" is an ability that is turned on and off:
;;   (savehist-mode 1).  It is called like a function, with 1 or -1.
;; - A "hook" is a list of functions Emacs calls at a given moment.
;;   `add-hook' adds one: here, at the end of startup.
;; - The backquote ` builds a list as the quote does, but a comma inside
;;   (,expression) inserts a computed value.  The lists of directories
;;   below need it.

;;; Code:

(require 'package)

;; Defined in early-init.el.  `defvar' does not overwrite it if it is
;; already there: this is only a safety net for loading this file alone.
(defvar intonaco-state-dir
  (file-name-as-directory
   (expand-file-name "intonaco" (or (getenv "XDG_STATE_HOME") "~/.local/state")))
  "Where Intonaco writes its state (see early-init.el).
A configuration built on Intonaco may set it first, to keep its own.")

(defun intonaco-state (name)
  "Path of NAME inside `intonaco-state-dir'."
  (expand-file-name name intonaco-state-dir))

;;;; Packages: Nix if it already put them on `load-path', else package.el

;; `locate-library' looks for a module without loading it.  If vertico is
;; already there, the flake put the packages in place.
;; `defvar' and not `defconst': it is decided once, at startup.  A `defconst' would decide
;; again when this file is loaded again, after package.el has put vertico there itself.
(defvar intonaco-packages-from-nix
  (and (locate-library "vertico") t)
  "Non-nil if the packages come ready-made (Nix flake).
In that case package.el downloads nothing.")

(setq package-user-dir (intonaco-state "elpa"))

;; early-init.el turns off the activation at startup, so it is done here.
;; Being on `load-path' is not enough: the autoloads (what makes
;; `vertico-mode' a known command before vertico is loaded) come only
;; with the activation.
(if intonaco-packages-from-nix
    (package-activate-all)
  (setq package-archives
        '(("gnu"    . "https://elpa.gnu.org/packages/")
          ("nongnu" . "https://elpa.nongnu.org/nongnu/")
          ("melpa"  . "https://melpa.org/packages/")))
  ;; MELPA numbers its versions by date, so by itself it would always win.  With the
  ;; priorities it gives only what the GNU archives, which sign their packages, do not have.
  (setq package-archive-priorities '(("gnu" . 30) ("nongnu" . 20) ("melpa" . 10)))
  (package-initialize))

;; use-package is a macro: it writes for us the repetitive code needed to
;; install, load and configure a package.  M-x pp-macroexpand-last-sexp
;; after a (use-package ...) form shows what it becomes.
(require 'use-package)
;; No `use-package-expand-minimally': if a package is missing, Emacs must
;; start all the same and say what is missing.
(setq use-package-always-ensure (not intonaco-packages-from-nix))

;;;; Memory after startup

;; `lambda' makes a function with no name, as in Racket.
(add-hook 'emacs-startup-hook
          (lambda ()
            (setq gc-cons-threshold (* 32 1024 1024)
                  gc-cons-percentage 0.1)))

;;;; State kept out of the configuration

(setq custom-file (intonaco-state "custom.el")
      backup-directory-alist `(("." . ,(intonaco-state "backup/")))
      auto-save-list-file-prefix (intonaco-state "auto-save/session-")
      auto-save-file-name-transforms `((".*" ,(intonaco-state "auto-save/") t))
      savehist-file (intonaco-state "history")
      recentf-save-file (intonaco-state "recent")
      save-place-file (intonaco-state "places")
      project-list-file (intonaco-state "projects")
      transient-history-file (intonaco-state "transient-history.el"))
;; Added, not assigned: with Nix the path already holds the grammars of the
;; package, and assigning it would hide them all.
(add-to-list 'treesit-extra-load-path (intonaco-state "tree-sitter") t)
(make-directory (intonaco-state "auto-save/") t)

(defcustom intonaco-project-dirs nil
  "Directories whose subdirectories are projects, known to Emacs from the start.
`C-x p p', and the spaces of Ponteggio, offer them, not only the projects
already visited.  A project is a directory under version control, one level
down.  Set it in `intonaco-settings-file', or with M-x customize-variable,
which keeps it in `custom-file'."
  :type '(repeat directory)
  :group 'project)

(defconst intonaco-settings-file
  (expand-file-name "intonaco/settings.el"
                    (or (getenv "XDG_CONFIG_HOME") "~/.config"))
  "The settings of this machine, if the file is there: what a system declares.
It is read before `custom-file', so that what one customizes wins.")

(when (file-exists-p intonaco-settings-file)
  (load intonaco-settings-file nil t))
(when (file-exists-p custom-file)
  (load custom-file nil t))

;; Each start, so that a project cloned since is there too.
(require 'project)
(let ((inhibit-message t))
  (seq-do (lambda (dir)
            (when (file-directory-p dir) (project-remember-projects-under dir)))
          intonaco-project-dirs))

;;;; Habits

(setq-default indent-tabs-mode nil      ; spaces, not tabs
              tab-width 4
              fill-column 80
              ;; A long line is never wrapped, anywhere (nowrap): it runs off
              ;; the right edge, marked with $.  To read prose in one buffer:
              ;; M-x toggle-truncate-lines.
              truncate-lines t)

(setq create-lockfiles nil              ; no .#file next to the sources
      make-backup-files t
      backup-by-copying t
      version-control t
      delete-old-versions t
      require-final-newline t
      sentence-end-double-space nil
      ring-bell-function #'ignore       ; #' names a function
      use-short-answers t               ; y/n instead of yes/no
      confirm-kill-processes nil
      scroll-margin 8                   ; scrolloff=8
      scroll-conservatively 101
      scroll-preserve-screen-position t
      display-line-numbers-type 'relative
      auto-revert-verbose nil
      global-auto-revert-non-file-buffers t)

(prefer-coding-system 'utf-8)
(set-default-coding-systems 'utf-8)

(savehist-mode 1)            ; remembers the minibuffer history
(recentf-mode 1)             ; remembers recently opened files
(save-place-mode 1)          ; reopens a file where you left it
(global-auto-revert-mode 1)  ; reloads files changed outside Emacs
(delete-selection-mode 1)    ; typing over a selection replaces it
(electric-pair-mode 1)       ; closes parentheses and quotes by itself
(show-paren-mode 1)          ; lights up the matching parenthesis

(provide 'intonaco-base)
;;; intonaco-base.el ends here
