;;; intonaco-code.el --- Languages, LSP, tree-sitter, git  -*- lexical-binding: t; -*-

;;; Commentary:
;; Large, mature tools: they are used, not rewritten.
;;
;; One language has a special place.  Racket is the language of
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
;;
;; One rule, in docs/ambiente.org: the environment of a file is that of the nearest .envrc, going
;; up its directories, and whatever starts from the file has it.
;;
;; By itself it gives a buffer its environment after the hooks of the mode, where the checkers
;; and the servers start: they would start without it.  So it is asked before them too.
(defun intonaco-code-envrc-first ()
  "Give a buffer its environment before the hooks of its mode run."
  (if envrc-global-mode
      (add-hook 'change-major-mode-after-body-hook #'envrc-global-mode-enable-in-buffer)
    (remove-hook 'change-major-mode-after-body-hook #'envrc-global-mode-enable-in-buffer)))

(defvar envrc--status)

(defun intonaco-code-envrc-missing ()
  "What the mode line says of a buffer left without its environment, or nil."
  (pcase (bound-and-true-p envrc--status)
    ((and status (or 'denied 'error))
     (propertize (format "envrc: %s" status) 'face 'warning))))

(add-to-list 'intonaco-look-segments #'intonaco-code-envrc-missing)

(use-package envrc
  :hook ((after-init . envrc-global-mode)
         (envrc-global-mode . intonaco-code-envrc-first)))

;;;; Racket: garzoncello

;; racket-mode keeps one Racket for every file, with the environment of the first one opened.
;; One Emacs holds them all, so each .envrc has its own Racket.
(defun intonaco-code-racket-of-envrc ()
  "Give this buffer the Racket of the nearest .envrc, if there is one."
  (when-let* ((directory (locate-dominating-file default-directory ".envrc")))
    (racket-add-back-end (expand-file-name directory))))

(defun intonaco-code-scribble-mode ()
  "`racket-hash-lang-mode', with the Racket of the nearest .envrc.
That mode starts Racket by itself, before any hook: so Racket is there first,
started from a buffer that has the environment."
  (interactive)
  (require 'racket-mode)
  (intonaco-code-racket-of-envrc)
  (unless (racket--cmd-open-p)
    (with-temp-buffer
      (fundamental-mode)   ; the global modes turn on, and envrc is one
      (racket-start-back-end)))
  (racket-hash-lang-mode))

(use-package racket-mode
  :mode ("\\.rkt\\'" . racket-mode)
  ;; Scribble files (#lang scribble/manual) are coloured by the reader of
  ;; their #lang: that is what `racket-hash-lang-mode' does.
  :mode ("\\.scrbl\\'" . intonaco-code-scribble-mode)
  ;; The last one here is the first to run: the Racket is chosen, then `racket-xp-mode' starts it.
  :hook ((racket-mode . racket-xp-mode)
         (racket-mode . intonaco-code-racket-of-envrc))
  :custom
  ;; racket-mode's REPL opens below, like a terminal.
  (racket-repl-buffer-name-function #'racket-repl-buffer-name-project))

;;;; LSP: eglot, shipped with Emacs

(use-package eglot
  :ensure nil
  :defer t
  :hook ((go-ts-mode haskell-mode haskell-ts-mode nix-mode nix-ts-mode gleam-ts-mode
          yaml-ts-mode terraform-mode intonaco-helm-mode)
         . eglot-ensure)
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

;; Level 4: every feature a tree-sitter mode knows, so that Ocra colours each by its role.
(setq treesit-font-lock-level 4)

;;;; The other languages

(use-package go-ts-mode
  :ensure nil
  :mode ("\\.go\\'" . go-ts-mode)
  :mode ("/go\\.mod\\'" . go-mod-ts-mode))

(use-package haskell-mode :defer t)
(use-package nix-mode :mode "\\.nix\\'")
(use-package gleam-ts-mode :mode "\\.gleam\\'")

;;;; Infrastructure: YAML, Helm, Terraform
;; YAML has its mode in Emacs (yaml-ts-mode) and its server in Intonaco's
;; package, because YAML is everywhere and belongs to no project.  The
;; servers of Terraform (terraform-ls) and of Helm (helm_ls) come from the
;; project's devShell, like the others.

;; No tree-sitter mode is packaged for Terraform: the classic one.
(use-package terraform-mode :mode "\\.tf\\(vars\\)?\\'")

;; The templates of a Helm chart are not YAML: they are Go templates that
;; write YAML, and a YAML server marks every {{ }} as an error.  So they
;; are a language of their own, with its grammar (gotmpl) and its server
;; (helm_ls).  The grammar colours what is inside {{ }}; the YAML around
;; it stays plain.
(define-derived-mode intonaco-helm-mode prog-mode "Helm"
  "The templates of a Helm chart: Go templates that write YAML."
  (setq-local comment-start "# ")
  (when (treesit-ready-p 'gotmpl)
    (treesit-parser-create 'gotmpl)
    (setq-local treesit-font-lock-feature-list
                '((comment) (keyword string) (function variable)))
    (setq-local treesit-font-lock-settings
                (treesit-font-lock-rules
                 :language 'gotmpl :feature 'comment
                 '((comment) @font-lock-comment-face)
                 :language 'gotmpl :feature 'string
                 '([(interpreted_string_literal) (raw_string_literal)] @font-lock-string-face)
                 :language 'gotmpl :feature 'keyword
                 '(["if" "else" "end" "range" "with" "define" "template" "block"]
                   @font-lock-keyword-face)
                 :language 'gotmpl :feature 'function
                 '((function_call function: (identifier) @font-lock-function-call-face))
                 :language 'gotmpl :feature 'variable
                 '((field name: (identifier) @font-lock-property-use-face)
                   (field_identifier) @font-lock-property-use-face
                   (variable) @font-lock-variable-use-face)))
    (treesit-major-mode-setup)))

(defun intonaco-helm-template ()
  "Choose the mode of a file under templates/: Helm's, inside a chart.
A chart is a directory with a Chart.yaml.  Outside one, the file gets
the mode it would have had without this rule."
  (cond ((locate-dominating-file default-directory "Chart.yaml") (intonaco-helm-mode))
        ((string-match-p "\\.ya?ml\\'" (buffer-file-name)) (yaml-ts-mode))
        (t (fundamental-mode))))

;; After treesit-auto (above), which fills `auto-mode-alist' too: the
;; last added comes first.
(add-to-list 'auto-mode-alist
             '("/templates/.*\\.\\(ya?ml\\|tpl\\)\\'" . intonaco-helm-template))

(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs '(intonaco-helm-mode . ("helm_ls" "serve"))))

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

;;;; Emacs Lisp: Sinopia

;; Sinopia (https://github.com/avit-io/sinopia) is a library, not a mode:
;; nothing is turned on here.  A file that uses it says (require 'sinopia),
;; and libro/11-sinopia.org shows what for.  With Nix it is among the
;; packages.  It is not on ELPA: without Nix it is taken from its
;; repository, the first time, and if that fails Emacs starts all the same.
(unless (or intonaco-packages-from-nix (locate-library "sinopia"))
  (with-demoted-errors "Sinopia: %S"
    (package-vc-install '(sinopia :url "https://github.com/avit-io/sinopia" :lisp-dir "lisp"))))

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
