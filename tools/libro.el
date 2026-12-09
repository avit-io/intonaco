;;; libro.el --- The examples of the book, evaluated  -*- lexical-binding: t; -*-

;;; Commentary:
;; The book (libro/*.org) shows Emacs Lisp examples with what Emacs answered under them, in the
;; #+RESULTS: that Org writes.  The answers are not typed by hand: this file evaluates every
;; block again, with Intonaco loaded, and either writes the answers back (make libro) or checks
;; that they are still the ones written (the test `intonaco-libro-is-current').  So the text cannot
;; drift away from the code: if Intonaco changes a key, the book has to say so.
;;
;; It runs after early-init.el and init.el, in an Emacs that has the packages:
;;
;;   emacs --batch -Q -l early-init.el -l init.el -l tools/libro.el -f intonaco-libro-update
;;
;; A block marked :eval no is shown and not evaluated: it changes something one would not want
;; changed while the book is built.

;;; Code:

(require 'org)
(require 'ob-emacs-lisp)
(require 'subr-x)                       ; named-let

(defvar intonaco-clipboard-copy-command)  ; lisp/intonaco-clipboard.el
(defvar intonaco-clipboard-paste-command)

(defconst intonaco-libro-dir
  (expand-file-name "../libro/" (file-name-directory (or load-file-name buffer-file-name)))
  "The directory of the book.")

(defun intonaco-libro-files ()
  "The chapters of the book, in order."
  (directory-files intonaco-libro-dir t "\\.org\\'"))

(defun intonaco-libro--evaluated (file)
  "The text of FILE with every block evaluated again, as a string."
  (with-temp-buffer
    (insert-file-contents file)
    ;; As if visiting the file, as the reader does: the same name, and libro/ as the directory.
    (rename-buffer (file-name-nondirectory file) t)
    (setq buffer-file-name file
          default-directory (file-name-directory file))
    ;; Docstrings quote as written, whatever the locale: curved quotes come and go with it.
    (let ((org-confirm-babel-evaluate nil)
          (text-quoting-style 'grave)
          ;; The examples kill and yank: not into the system's clipboard, and above all not
          ;; from it, or what was last copied elsewhere would be written into the book.
          ;; Without its programs the clipboard mode stays on (chapter 8 shows it) and does nothing.
          (intonaco-clipboard-copy-command nil)
          (intonaco-clipboard-paste-command nil))
      (delay-mode-hooks (org-mode))
      (condition-case err
          (org-babel-execute-buffer)
        (error (error "%s, line %d: %s" (file-name-nondirectory file)
                      (line-number-at-pos) (error-message-string err)))))
    (set-buffer-modified-p nil)
    (setq buffer-file-name nil)
    (buffer-string)))

(defun intonaco-libro-update ()
  "Evaluate every block of the book and write the answers into its files."
  (dolist (file (intonaco-libro-files))
    (let ((text (intonaco-libro--evaluated file)))
      (with-temp-file file (insert text))
      (message "%s" (file-name-nondirectory file)))))

(defun intonaco-libro--first-difference (file)
  "Nil if the answers written in FILE are what Emacs answers now.
Otherwise a string: the first line that differs, as written and as evaluated."
  (named-let next ((written (split-string (with-temp-buffer (insert-file-contents file) (buffer-string))
                                         "\n"))
                   (now (split-string (intonaco-libro--evaluated file) "\n"))
                   (line 1))
    (cond ((and (null written) (null now)) nil)
          ((and written now (string= (car written) (car now)))
           (next (cdr written) (cdr now) (1+ line)))
          (t (format "%s:%d\n  written: %s\n  now:     %s"
                     (file-name-nondirectory file) line (car written) (car now))))))

(defun intonaco-libro-check ()
  "Exit with an error if some chapter has stale answers (for batch use).
Prints, for each such chapter, the first line that differs."
  (let ((stale (remq nil (mapcar #'intonaco-libro--first-difference (intonaco-libro-files)))))
    (princ (if stale (mapconcat #'identity stale "\n") "the book is current"))
    (terpri)
    (kill-emacs (if stale 1 0))))

(provide 'libro)
;;; libro.el ends here
