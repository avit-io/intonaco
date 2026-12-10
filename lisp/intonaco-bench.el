;;; intonaco-bench.el --- The workbench: recipes and notebooks per project  -*- lexical-binding: t; -*-

;;; Commentary:
;; The bench is where Intonaco meets the projects of avit-io.  It does
;; two things:
;;
;; - It recognizes which "workshop" you are in (garzoncello, bottega,
;;   Intonaco itself, or others you add) and offers its recipes: the
;;   commands one always runs in that project.  `intonaco-bench-recipe'
;;   lists them, you pick one, it starts in a compilation buffer where
;;   M-g n and M-g p jump from one error to the next.
;;
;; - It gives you a notebook: one file per project, outside the
;;   repository, where to type the examples instead of only reading
;;   them, as garzoncello asks.  In Racket, C-c C-k runs it and opens
;;   the prompt; in bottega, `bottega-mode' checks it at every pause.
;;
;; For beginners -- what reading this file teaches:
;;
;; - `defcustom' declares a variable the user can change, also from
;;   M-x customize.  Here the variable is a table: adding a workshop
;;   means adding a list, without writing code.
;; - A "plist" is a list of key-value pairs written in a row:
;;   (:marker "x" :lang racket).  `plist-get' reads a key.
;; - `let' with `default-directory' changes the current directory only
;;   for the time of that `let': this is the "dynamic binding" of Emacs
;;   Lisp, the one Racket does not have (see libro/07-leggere.org).
;; - Functions with -- in their name are private by convention, and are
;;   pure: they receive everything they need as arguments.  That is why
;;   the tests exercise them without opening real projects.
;;
;; A library: it depends on Emacs and on `intonaco-tmux'; loading it
;; changes nothing.

;;; Code:

(require 'project)
(require 'subr-x)
(require 'intonaco-tmux)

(defgroup intonaco-bench nil
  "Recipes and notebooks per project."
  :group 'tools
  :prefix "intonaco-bench-")

(defcustom intonaco-bench-workshops
  '((garzoncello
     :marker "libro/garzoncello.scrbl"
     :lang "racket/base"
     :recipes (("build the book"        "nix build .#site")
               ("check from scratch"    "nix flake check")
               ("Racket prompt"         "racket" tmux)))
    (bottega
     :marker "lisp/bottega-check.el"
     :lang "bottega"
     :recipes (("check this module"     "make check M=%f")
               ("language tests"        "make test")
               ("the site"              "make site")
               ("check from scratch"    "nix flake check")))
    (intonaco
     :marker "lisp/intonaco-base.el"
     :lang "racket/base"
     :recipes (("test"                      "make test")
               ("redraw the logo"           "make logo")
               ("check from scratch"        "nix flake check")))
    (scalpello
     :marker "lisp/scalpello-base.el"
     :lang "racket/base"
     :recipes (("test"                      "make test")
               ("the site"                  "nix build .#site")
               ("redraw the logo"           "make logo")
               ("check the cores"           "make core")
               ("check from scratch"        "nix flake check"))))
  "The workshops the bench can recognize.
Each entry is (NAME :marker FILE :lang LANG :recipes RECIPES).

:marker  a file found only in that project, relative to its root.
:lang    the #lang of the notebook, or bottega for a bottega module.
:recipes lists (NAME COMMAND [WHERE]).  In COMMAND, %f becomes the
         buffer's file, relative to the root.  WHERE is `compile' (the
         default: a compilation buffer) or `tmux' (a tmux window, for
         interactive commands such as a prompt)."
  :type '(alist :key-type symbol :value-type plist))

(defcustom intonaco-bench-wrap "nix develop --command sh -c %s"
  "How to run a command in the project's Nix environment.
Used when the project has a flake.nix but the environment is not loaded
already (for instance by direnv with envrc).  nil to never wrap."
  :type '(choice string (const nil)))

(defcustom intonaco-bench-notebooks
  (expand-file-name "notebooks/"
                    (if (boundp 'intonaco-state-dir)
                        intonaco-state-dir
                      user-emacs-directory))
  "Directory of the notebooks, one per workshop."
  :type 'directory)

;;;; Pure functions

(defun intonaco-bench--recognize (root workshops)
  "The entry of WORKSHOPS whose marker exists under ROOT, or nil."
  ;; `seq-find' returns the first element the function says yes to.
  (seq-find (lambda (entry)
              (file-exists-p
               (expand-file-name (plist-get (cdr entry) :marker) root)))
            workshops))

(defun intonaco-bench--command (recipe file root &optional wrap)
  "The shell command of RECIPE, ready to run in ROOT.
FILE is the buffer's file (or nil); WRAP, if non-nil, is a template
like `intonaco-bench-wrap'."
  (let* ((template (nth 1 recipe))
         (relative (and file (file-relative-name file root)))
         (command
          (if (string-search "%f" template)
              (if relative
                  (string-replace "%f" (shell-quote-argument relative) template)
                (user-error "The recipe «%s» wants a file" (car recipe)))
            template)))
    (if wrap
        (format wrap (shell-quote-argument command))
      command)))

(defun intonaco-bench--needs-nix-p (root environment)
  "Non-nil if ROOT has a flake and ENVIRONMENT is not Nix's already.
ENVIRONMENT is a list of \"VAR=value\", like `process-environment'."
  (and (file-exists-p (expand-file-name "flake.nix" root))
       (not (seq-some (lambda (v) (string-prefix-p "IN_NIX_SHELL=" v))
                      environment))))

;;;; Context

(defun intonaco-bench--root ()
  "Root of the current project."
  (if-let* ((project (project-current nil)))
      (expand-file-name (project-root project))
    (user-error "You are not in a project")))

(defun intonaco-bench-workshop ()
  "The workshop of the current project: (NAME . PLIST), or nil."
  (intonaco-bench--recognize (intonaco-bench--root) intonaco-bench-workshops))

;;;; Commands

;;;###autoload
(defun intonaco-bench-recipe ()
  "Pick a recipe of the current workshop and run it."
  (interactive)
  (let* ((root (intonaco-bench--root))
         (entry (or (intonaco-bench--recognize root intonaco-bench-workshops)
                    (user-error "The bench does not know this project: see `intonaco-bench-workshops'")))
         (recipes (plist-get (cdr entry) :recipes))
         (name (completing-read (format "Recipe (%s): " (car entry))
                                (mapcar #'car recipes) nil t))
         (recipe (assoc name recipes))
         (wrap (and intonaco-bench-wrap
                    (intonaco-bench--needs-nix-p root process-environment)
                    intonaco-bench-wrap))
         (command (intonaco-bench--command recipe buffer-file-name root wrap)))
    (if (eq (nth 2 recipe) 'tmux)
        (let ((default-directory root))
          (intonaco-tmux-window command))
      ;; `compile' works in `default-directory': we bind it to the root
      ;; for this call only.
      (let ((default-directory root))
        (compile command)))))

;;;###autoload
(defun intonaco-bench-notebook ()
  "Open the notebook of the current workshop: a file outside the repository.
A Racket file, or a bottega module when the workshop's :lang is bottega."
  (interactive)
  (let* ((entry (intonaco-bench-workshop))
         (name (if entry (symbol-name (car entry)) "general"))
         (lang (or (plist-get (cdr entry) :lang) "racket/base"))
         (bottega (equal lang "bottega"))
         (file (expand-file-name (concat name (if bottega ".bot" ".rkt")) intonaco-bench-notebooks)))
    (make-directory intonaco-bench-notebooks t)
    (unless (file-exists-p file)
      (with-temp-file file
        (if bottega
            (insert ";;; " name ".bot  -*- mode: bottega -*-\n"
                    ";; Notebook of " name ": the examples get typed here.\n"
                    ";; It is checked at every pause: errors and TODO goals appear\n"
                    ";; where they are, the type of a declaration in the echo area.\n\n")
          (insert "#lang " lang "\n"
                  ";; Notebook of " name ": the examples get typed here.\n"
                  ";; C-c C-k runs the file and opens the prompt; C-x C-e evaluates\n"
                  ";; the expression before the cursor.\n\n"))))
    (find-file file)
    (goto-char (point-max))))

(provide 'intonaco-bench)
;;; intonaco-bench.el ends here
