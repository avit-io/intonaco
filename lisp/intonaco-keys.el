;;; intonaco-keys.el --- Every global key, in one place  -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs says whose each key is, and Intonaco keeps to it:
;;
;;   C-x ...            Emacs: files, windows, tabs, the project (C-x p)
;;   C-c and a letter   the user, that is this configuration
;;   C-c C-...          the mode of the buffer
;;
;; So what Emacs has already keeps its key, and where Intonaco has a better
;; command for the same question, the command changes and the key does not.
;; Only what Emacs has not is on C-c:
;;
;;   C-c l     the language: actions, rename, format, diagnostics
;;   C-c r, R  a recipe of the project, the last one again
;;   C-c q     the notebook
;;   C-c s     a line suggested by a model, at the cursor
;;   C-c o     Ocra, light or dark
;;   C-c u     the tree of the undos
;;   C-c p     Ponteggio (lisp/intonaco-ponteggio.el)
;;
;; This is the only module of Intonaco that touches the global map.  A
;; configuration built on it takes other letters of C-c.
;;
;; For beginners: a "keymap" is a table from keys to commands.  The
;; global map holds everywhere; each major mode has its own, which takes
;; precedence.  A keymap can contain another keymap: pressing C-c l enters
;; `intonaco-lsp-map'.  `defvar-keymap' writes them as pairs "key" command.
;; A command's name is written with #' in front: it is a named function,
;; not a variable.  To learn what a key does: C-h k and then the key.

;;; Code:

(require 'project)
(require 'intonaco-bench)
(require 'ocra-theme nil t)

;; The keys of Emacs, with a better command.
(keymap-global-set "C-x b" #'consult-buffer)
(keymap-global-set "C-x C-b" #'ibuffer)
(keymap-global-set "M-y" #'consult-yank-pop)
(keymap-set project-prefix-map "g" #'consult-ripgrep)
(keymap-set project-prefix-map "b" #'consult-project-buffer)

;; In a frame of emacsclient it would suspend the client, and leave an empty terminal.
(keymap-global-unset "C-z")

;; The keys of the user.
(defvar-keymap intonaco-lsp-map
  :doc "Language: eglot actions."
  "a" #'eglot-code-actions
  "r" #'eglot-rename
  "f" #'eglot-format
  "d" #'flymake-show-buffer-diagnostics)

(keymap-global-set "C-c l" intonaco-lsp-map)
(keymap-global-set "C-c r" #'intonaco-bench-recipe)
(keymap-global-set "C-c R" #'recompile)
(keymap-global-set "C-c q" #'intonaco-bench-notebook)
(keymap-global-set "C-c s" #'minuet-show-suggestion)
(keymap-global-set "C-c o" #'ocra-theme-toggle)
(keymap-global-set "C-c u" #'vundo)

;; Discover a map without learning it by heart: after a prefix, wait half a
;; second and the list appears.
(use-package which-key
  :init (which-key-mode 1)
  :custom (which-key-idle-delay 0.4))

(provide 'intonaco-keys)
;;; intonaco-keys.el ends here
