;;; intonaco-code.el --- Languages, LSP, tree-sitter, git  -*- lexical-binding: t; -*-

;;; Commentary:
;; Large, mature tools: they are used, not rewritten.
;;
;; Two languages have a special place.  Racket is the language of
;; garzoncello: racket-mode brings a real prompt (REPL) and
;; `racket-xp-mode', which checks the file as you write.
;;
;; The tools of a project (LSP servers, Racket with the right collections)
;; come from the project's devShell: envrc reads them from direnv for each
;; buffer, so Emacs sees the same environment as `nix develop'.
;;
;; For beginners: a "major mode" is the main mode of a buffer, one at a
;; time (racket-mode, go-ts-mode...); it decides colours, indentation and
;; local keys.  `auto-mode-alist' is the table that picks the major mode
;; from the file name: a list of pairs (REGULAR-EXPRESSION . MODE).
;; In \\.go\\' the first \\. is a real dot and \\' means "end of the name".

;;; Code:

(require 'subr-x)

;;;; The project's environment: direnv per buffer

;; envrc must be turned on last, after the other hooks: that is why we
;; hang it at the end of startup (`after-init-hook').
(use-package envrc
  :hook (after-init . envrc-global-mode))

;;;; Racket: garzoncello

(use-package racket-mode
  :mode ("\\.rkt\\'" . racket-mode)
  ;; Scribble files (#lang scribble/manual) are coloured by the reader of
  ;; their #lang: that is what `racket-hash-lang-mode' does.
  :mode ("\\.scrbl\\'" . racket-hash-lang-mode)
  :hook (racket-mode . racket-xp-mode)
  :custom
  ;; racket-mode's REPL opens below, like a terminal.
  (racket-repl-buffer-name-function #'racket-repl-buffer-name-project))

;;;; LSP: eglot, shipped with Emacs

(use-package eglot
  :ensure nil
  :defer t
  :hook ((go-ts-mode haskell-mode haskell-ts-mode nix-mode nix-ts-mode gleam-ts-mode) . eglot-ensure)
  :custom
  (eglot-autoshutdown t)
  (eglot-sync-connect nil)
  :config
  (add-to-list 'eglot-server-programs '(gleam-ts-mode . ("gleam" "lsp")))
  (add-to-list 'eglot-server-programs '(haskell-ts-mode . ("haskell-language-server-wrapper" "--lsp"))))

;;;; Tree-sitter
;; The rule: where a language has a tree-sitter mode, that is its mode.
;; treesit-auto applies it: it sends the classic mode (nix-mode) to the
;; tree-sitter one (nix-ts-mode) when the grammar is there, and leaves
;; the classic one as the fallback when it is not.  So a language enters
;; the rule by adding its -ts-mode package, with no line here.
;; With the flake the grammars are already in the package; without it,
;; treesit-auto asks permission to compile them.

(use-package treesit-auto
  :custom (treesit-auto-install 'prompt)
  :config
  (treesit-auto-add-to-auto-mode-alist 'all)
  (global-treesit-auto-mode 1))

;;;; The other languages

(use-package go-ts-mode
  :ensure nil
  :mode ("\\.go\\'" . go-ts-mode)
  :mode ("/go\\.mod\\'" . go-mod-ts-mode))

(use-package haskell-mode :defer t)
(use-package nix-mode :mode "\\.nix\\'")
(use-package gleam-ts-mode :mode "\\.gleam\\'")

;; Agda ships its mode together with the compiler: we load it only when
;; needed, asking `agda-mode locate' where it lives.
(defun intonaco-agda ()
  "Load agda2-mode from the Agda installation and turn it on."
  (interactive)
  (unless (fboundp 'agda2-mode)
    (let ((path (and (executable-find "agda-mode")
                     (string-trim
                      (let ((coding-system-for-read 'utf-8))
                        (shell-command-to-string "agda-mode locate"))))))
      (if (and path (file-exists-p path))
          (load-file path)
        (user-error "Agda not found: `agda-mode' must be on the PATH"))))
  (agda2-mode))

(add-to-list 'auto-mode-alist '("\\.l?agda\\'" . intonaco-agda))
(add-to-list 'auto-mode-alist '("\\.lagda\\.md\\'" . intonaco-agda))

;;;; Git and history

(use-package magit
  :defer t
  :custom (magit-display-buffer-function
           #'magit-display-buffer-same-window-except-diff-v1))

;; vundo shows the undo history as a tree (undotree).
(use-package vundo
  :defer t
  :config (setq vundo-glyph-alist vundo-unicode-symbols))

;; The compilation buffer (the bench recipes) follows the output and
;; colours the ANSI sequences of the commands.
(use-package compile
  :ensure nil
  :custom
  (compilation-scroll-output 'first-error)
  (compilation-ask-about-save nil)
  :hook (compilation-filter . ansi-color-compilation-filter))

(provide 'intonaco-code)
;;; intonaco-code.el ends here
