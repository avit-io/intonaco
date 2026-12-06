;;; intonaco-keys.el --- Every global key, in one place  -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs's native keys plus a "leader" map on C-z.
;; C-z normally suspends Emacs: inside tmux that is of no use, and it is
;; one of the few comfortable keys that reach every terminal intact.
;;
;;   Primeagen (Neovim)        Intonaco
;;   <leader>pf  find_files    C-z p f   project-find-file
;;   <leader>ps  grep_string   C-z p s   consult-ripgrep
;;   <leader>pv  netrw         C-z p v   dired-jump
;;   <leader>u   undotree      C-z u     vundo
;;   <leader>gs  fugitive      C-z g     magit-status
;;   C-f         sessionizer   C-z f     intonaco-tmux-sessionizer
;;
;;   and for the world of garzoncello:
;;               recipes       C-z r     intonaco-bench-recipe
;;               notebook      C-z q     intonaco-bench-notebook
;;               light/dark    C-z o     intonaco-ocra-toggle
;;
;; This is the only module of Intonaco that touches the global map.  A
;; configuration built on it adds its own keys to `intonaco-leader-map'
;; (Scalpello: the harpoon, the commands in bottega, the tavole on C-z SPC).
;;
;; For beginners: a "keymap" is a table from keys to commands.  The
;; global map holds everywhere; each major mode has its own, which takes
;; precedence.  A keymap can contain another keymap: pressing C-z enters
;; `intonaco-leader-map', pressing p next enters `intonaco-project-map'.
;; `defvar-keymap' writes them as pairs "key" command.
;; A command's name is written with #' in front: it is a named function,
;; not a variable.  To learn what a key does: C-h k and then the key.

;;; Code:

(require 'intonaco-tmux)
(require 'intonaco-bench)
(require 'intonaco-ocra)

(defvar-keymap intonaco-project-map
  :doc "Project: find and search."
  "f" #'project-find-file
  "s" #'consult-ripgrep
  "v" #'dired-jump
  "b" #'consult-project-buffer
  "c" #'project-compile)

(defvar-keymap intonaco-lsp-map
  :doc "Language: eglot actions."
  "a" #'eglot-code-actions
  "r" #'eglot-rename
  "f" #'eglot-format
  "d" #'flymake-show-buffer-diagnostics)

(defvar-keymap intonaco-leader-map
  :doc "The leader map, on C-z: Intonaco's keys, and those of what is built on it."
  "p" intonaco-project-map
  "l" intonaco-lsp-map
  ;; tmux
  "f" #'intonaco-tmux-sessionizer
  "t" #'intonaco-tmux-window
  "s" #'intonaco-tmux-send
  ;; bench
  "r" #'intonaco-bench-recipe
  "R" #'recompile
  "q" #'intonaco-bench-notebook
  ;; look
  "o" #'intonaco-ocra-toggle
  ;; tools
  "u" #'vundo
  "g" #'magit-status
  "b" #'consult-buffer)

(keymap-global-set "C-z" intonaco-leader-map)

;; A few touches to the native keys.
(keymap-global-set "C-x C-b" #'ibuffer)
(keymap-global-set "M-y" #'consult-yank-pop)
(keymap-global-set "C-x b" #'consult-buffer)

;; Discover the leader map without learning it by heart: after C-z, wait
;; half a second and the list appears.
(use-package which-key
  :init (which-key-mode 1)
  :custom (which-key-idle-delay 0.4))

(provide 'intonaco-keys)
;;; intonaco-keys.el ends here
