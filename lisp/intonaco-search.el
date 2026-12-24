;;; intonaco-search.el --- Completion and search in the project  -*- lexical-binding: t; -*-

;;; Commentary:
;; The place of Telescope.  Small packages that improve Emacs's own
;; `completing-read' instead of replacing it, so that every command
;; benefits: M-x, C-x C-f, C-x b, and our bench recipes.
;;
;; The project is that of project.el, the one of the file at hand.
;;
;; For beginners -- how to read a `use-package':
;;
;;   (use-package NAME
;;     :init    code to run at once, before loading the package
;;     :config  code to run after loading it
;;     :custom  (variable value) to set
;;     :defer t load the package only when needed
;;     :ensure nil  it ships with Emacs, nothing to download)
;;
;; The "minibuffer" is the line at the bottom where Emacs asks you
;; questions: vertico turns it into a vertical list, orderless lets you
;; type pieces of words in any order, marginalia adds notes in the margin.

;;; Code:

(use-package vertico
  :init (vertico-mode 1)
  :custom
  (vertico-cycle t)
  (vertico-count 12))

(use-package orderless
  :custom
  ;; Orderless first; if it finds nothing, the classic completion.
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  (completion-category-overrides '((file (styles partial-completion)))))

(use-package marginalia
  :init (marginalia-mode 1))

;; The same in the buffer: while a word is being typed, a small menu by
;; the cursor with what the language server (eglot) or the mode proposes.
;; RET takes the candidate, C-n and C-p move, C-g closes.  By hand: C-M-i.
;; The menu is a small frame: in a terminal it needs Emacs 31.
(use-package corfu
  :init (global-corfu-mode 1)
  :custom
  (corfu-auto t)
  (corfu-cycle t))

;; Where no language proposes anything (YAML, prose), the words of the
;; open buffers: what M-/ does, inside the same menu.  It goes last (90),
;; after what the mode knows.
;; ponytail: a mode whose own completion answers "nothing" stops the search
;; before this; if the words are missed there, join them with `cape-capf-super'.
(use-package cape
  :init (add-hook 'completion-at-point-functions #'cape-dabbrev 90))

;; A line suggested by a model, in grey at the cursor: only when one asks for it, C-c s.  TAB
;; takes it, C-g sends it away, and to go on writing is enough too.  The model is a small one
;; made to fill a hole, on this machine: with nothing said, minuet would send the text around
;; the cursor to a service.  It is served by Ollama, and has to be there:
;;
;;   ollama pull qwen2.5-coder:1.5b
;;
;; If nothing comes, the reason is in the buffer *minuet*: it does not say it in the echo area.
;;
;; ponytail: what it reads is short, 512 characters, for a machine with no GPU.  With one,
;; more context and `minuet-auto-suggestion-mode', which suggests as one writes.
(use-package minuet
  :defer t
  :custom
  (minuet-provider 'openai-fim-compatible)
  (minuet-n-completions 1)
  (minuet-context-window 512)
  (minuet-request-timeout 10)
  (minuet-show-error-message-on-minibuffer t)
  :config
  ;; What comes first in a property list is what counts.
  (setq minuet-openai-fim-compatible-options
        (append '( :name "Ollama"
                   :end-point "http://localhost:11434/v1/completions"
                   ;; Ollama wants no key, and minuet wants a variable that is there.
                   :api-key "TERM"
                   :model "qwen2.5-coder:1.5b"
                   :optional (:max_tokens 56))
                minuet-openai-fim-compatible-options))
  (keymap-set minuet-active-mode-map "TAB" #'minuet-accept-suggestion)
  (keymap-set minuet-active-mode-map "C-g" #'minuet-dismiss-suggestion))

(use-package consult
  :defer t
  :custom
  (consult-narrow-key "<")
  ;; Eglot's "go to definition" goes through consult as well.
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref))

(use-package dired
  :ensure nil
  :custom
  (dired-listing-switches "-alh --group-directories-first")
  (dired-kill-when-opening-new-dired-buffer t)
  (dired-dwim-target t))

(provide 'intonaco-search)
;;; intonaco-search.el ends here
