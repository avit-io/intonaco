;;; intonaco-search.el --- Completion and search in the project  -*- lexical-binding: t; -*-

;;; Commentary:
;; The place of Telescope.  Small packages that improve Emacs's own
;; `completing-read' instead of replacing it, so that every command
;; benefits: M-x, C-x C-f, C-x b, and our bench recipes.
;;
;; The project is that of project.el; *switching* project is the job of
;; tmux, not of Emacs.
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
(use-package corfu
  :init (global-corfu-mode 1)
  :custom
  (corfu-auto t)
  (corfu-cycle t))

;; In a terminal Emacs 30 cannot draw corfu's menu (it is a small frame):
;; corfu-terminal draws it with text.  From Emacs 31 the terminal can.
(use-package corfu-terminal
  :if (not (featurep 'tty-child-frames))
  :init (corfu-terminal-mode 1))

;; Where no language proposes anything (YAML, prose), the words of the
;; open buffers: what M-/ does, inside the same menu.  It goes last (90),
;; after what the mode knows.
;; ponytail: a mode whose own completion answers "nothing" stops the search
;; before this; if the words are missed there, join them with `cape-capf-super'.
(use-package cape
  :init (add-hook 'completion-at-point-functions #'cape-dabbrev 90))

(use-package consult
  :defer t
  :custom
  (consult-narrow-key "<")
  ;; Eglot's "go to definition" goes through consult as well.
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref))

(use-package project
  :ensure nil
  :custom
  ;; Inside a session one works on one project only: no switch menu.
  (project-switch-commands #'project-find-file))

(use-package dired
  :ensure nil
  :custom
  (dired-listing-switches "-alh --group-directories-first")
  (dired-kill-when-opening-new-dired-buffer t)
  (dired-dwim-target t))

(provide 'intonaco-search)
;;; intonaco-search.el ends here
