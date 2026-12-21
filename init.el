;;; init.el --- Intonaco: entry point  -*- lexical-binding: t; -*-

;;; Commentary:
;; The init holds no configuration: it lists the modules in the order
;; they must be loaded, and turns on the modes of the house libraries.
;;
;;   configuration (they change Emacs when loaded)
;;     base      basic settings and package management
;;     look      the Ocra theme, mode line, line numbers
;;     search    completion and search in the project
;;     code      LSP, tree-sitter, git, languages
;;     ponteggio agents and terminals in buffers, and who waits for you
;;     keys      the only place with global keys; it goes last
;;
;;   house libraries (they only define; their tests are in test/)
;;     ocra      the colours of Ocra as a theme
;;     daemon    a terminal opened again finds its tabs
;;     clipboard the system clipboard from the terminal
;;     bench     recipes and notebooks per project
;;
;; A configuration built on Intonaco (Scalpello) loads this file first,
;; and then its own: it adds, and changes nothing that is here.
;;
;; For beginners: `require' loads a module unless it is already loaded.
;; Emacs looks for it in the directories of `load-path', in a file of the
;; same name; the module, at its end, says `(provide 'name)' so that it
;; can be found.  To explore: C-h f (function), C-h v (variable), C-h k
;; (key).  With the cursor after a closing parenthesis, C-x C-e evaluates
;; that expression: try it below with (+ 1 2).

;;; Code:

(defconst intonaco-dir
  (file-name-directory (file-truename (or load-file-name buffer-file-name)))
  "Directory of the configuration (the repository, or its Nix store path).")

;; `add-to-list' adds at the head of a list, unless already there.
(add-to-list 'load-path (expand-file-name "lisp" intonaco-dir))

(require 'intonaco-base)
(require 'intonaco-look)
(require 'intonaco-search)
(require 'intonaco-code)
(require 'intonaco-ponteggio)
(require 'intonaco-daemon)
(require 'intonaco-clipboard)
(require 'intonaco-bench)
(require 'intonaco-keys)

;; Libraries do nothing when loaded: they are turned on here.
;; An argument of 1 turns a mode on, -1 turns it off.
(intonaco-clipboard-mode 1)
(when (daemonp) (intonaco-daemon-mode 1))

;;; init.el ends here
