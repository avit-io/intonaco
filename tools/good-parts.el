;;; good-parts.el --- The subset of Emacs Lisp that Intonaco is written in  -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs Lisp has no #lang: nothing in Emacs restricts a file to a part of the language.  The
;; subset is kept by a rule, and the rule is made checkable here; the test
;; `intonaco-keeps-to-the-good-parts' runs it on Intonaco itself.  The rules and their reasons are
;; told in libro/10-parti-buone.org.
;;
;; 1. Every file starts with lexical-binding: t.
;; 2. A local name (a parameter, a name of let, of named-let, of dolist...) is never assigned
;;    again: no setq, setf, push, pop, cl-incf, cl-decf on it.  A value is built by functions
;;    (seq-map, seq-reduce, named-let), not by changing a variable.  `setq' stays for the global
;;    variables of Emacs: that is configuration, the shell around the pure core.
;; 3. No destructive functions, and none of the forms in `intonaco-good-parts-forbidden'.
;;
;; The check reads the source as written, without expanding macros: a macro like `named-let'
;; expands to a loop with setq, which is its business, not ours.  It knows the binding forms
;; listed in `intonaco-good-parts--binders'; a name bound by some other macro is not seen as local,
;; so the check can miss something, but it does not complain without reason.

;;; Code:

(require 'seq)
(require 'subr-x)                       ; named-let

(defconst intonaco-good-parts-forbidden
  '((nreverse . "destructive: use `reverse'")
    (nconc    . "destructive: use `append'")
    (mapcan   . "destructive (it glues with nconc): use `seq-mapcat'")
    (delete   . "destructive: use `remove' or `seq-remove'")
    (delq     . "destructive: use `remq'")
    (sort     . "destructive in its old form: use `seq-sort'")
    (setcar   . "changes a list in place: build a new one")
    (setcdr   . "changes a list in place: build a new one")
    (cl-loop  . "a language of its own, imperative: use seq, named-let, recursion")
    (eval     . "loses the lexical scope: use a function, or a macro")
    (defadvice . "obsolete: use `advice-add', and only if nothing else will do"))
  "Forms that Intonaco does not use, each with the reason and what to use instead.")

(defconst intonaco-good-parts--assigners '(setq setf push pop cl-incf cl-decf)
  "Forms that assign a variable: forbidden on a local name.")

(defun intonaco-good-parts--names (bindings)
  "The names bound by BINDINGS, as in let: (a (b 1) (c 2)) gives (a b c).
In argument lists the &-keywords are skipped, and (name default) gives name."
  (seq-mapcat (lambda (b)
                (cond ((and (symbolp b) (not (string-prefix-p "&" (symbol-name b)))) (list b))
                      ((and (consp b) (symbolp (car b))) (list (car b)))))
              (and (listp bindings) bindings)))

(defun intonaco-good-parts--binders (form)
  "If FORM binds local names, a list (NAMES INITS BODY); otherwise nil.
INITS are the forms evaluated outside the new names, BODY those inside."
  (pcase form
    (`(,(or 'let 'let* 'letrec 'when-let* 'if-let* 'and-let*) ,bindings . ,body)
     (list (intonaco-good-parts--names bindings)
           (seq-mapcat (lambda (b) (and (consp b) (cdr b))) (and (listp bindings) bindings))
           body))
    (`(named-let ,_ ,bindings . ,body)
     (list (intonaco-good-parts--names bindings)
           (seq-mapcat (lambda (b) (and (consp b) (cdr b))) bindings)
           body))
    (`(lambda ,args . ,body) (list (intonaco-good-parts--names args) nil body))
    (`(,(or 'defun 'defmacro 'defsubst 'cl-defun 'cl-defmacro) ,_ ,args . ,body)
     (list (intonaco-good-parts--names args) nil body))
    (`(,(or 'dolist 'dotimes) (,var . ,inits) . ,body) (list (list var) inits body))
    (`(condition-case ,var ,bodyform . ,handlers)
     (list (and var (list var)) (list bodyform) handlers))))

(defun intonaco-good-parts--elements (list)
  "The elements of LIST, a list that may end in a dotted pair."
  (named-let next ((rest list) (found nil))
    (cond ((consp rest) (next (cdr rest) (cons (car rest) found)))
          (rest (reverse (cons rest found)))
          (t (reverse found)))))

(defun intonaco-good-parts--assigned (form)
  "The variables that FORM assigns, if it is an assignment.
The assignments are those of `intonaco-good-parts--assigners'."
  (pcase form
    (`(,(or 'setq 'setf) . ,pairs)
     (seq-filter #'symbolp
                 (seq-map-indexed (lambda (x i) (and (zerop (% i 2)) x))
                                  (intonaco-good-parts--elements pairs))))
    (`(push ,_ ,(and place (pred symbolp))) (list place))
    (`(,(or 'pop 'cl-incf 'cl-decf) ,(and place (pred symbolp)) . ,_) (list place))))

(defun intonaco-good-parts-check-form (form &optional locals)
  "The violations in FORM, a list of strings; LOCALS are the local names around it."
  (pcase form
    ((pred atom) nil)
    (`(quote . ,_) nil)
    (`(function ,(and name (pred symbolp)))
     (let ((reason (alist-get name intonaco-good-parts-forbidden)))
       (and reason (list (format "#'%s: %s" name reason)))))
    (_
     (let* ((head (car form))
            (reason (alist-get head intonaco-good-parts-forbidden))
            (binder (intonaco-good-parts--binders form))
            (check (lambda (scope) (lambda (part) (intonaco-good-parts-check-form part scope)))))
       (append
        (and reason (list (format "%s: %s" head reason)))
        (seq-map (lambda (name) (format "%s assigns the local name `%s' again" head name))
                 (seq-filter (lambda (name) (memq name locals))
                             (intonaco-good-parts--assigned form)))
        (if binder
            (pcase-let ((`(,names ,inits ,body) binder))
              (append (seq-mapcat (funcall check locals) inits)
                      (seq-mapcat (funcall check (append names locals))
                                  (intonaco-good-parts--elements body))))
          (seq-mapcat (funcall check locals) (intonaco-good-parts--elements form))))))))

(defun intonaco-good-parts-check-file (file)
  "The violations in FILE, each a string that begins with FILE:LINE."
  (with-temp-buffer
    (insert-file-contents file)
    ;; The syntax of Emacs Lisp, so that `forward-comment' knows what a comment is.
    (set-syntax-table emacs-lisp-mode-syntax-table)
    (let ((name (file-relative-name file))
          (lexical (save-excursion
                     (goto-char (point-min))
                     (re-search-forward "lexical-binding: *t" (line-end-position) t))))
      (append
       (and (not lexical) (list (format "%s:1: no lexical-binding: t on the first line" name)))
       (named-let next ((found nil))
         (let* ((start (progn (forward-comment (buffer-size)) (point)))
                (form (condition-case nil (read (current-buffer)) (end-of-file 'end))))
           (if (eq form 'end)
               found
             (next (append found
                           (seq-map (lambda (v) (format "%s:%d: %s" name (line-number-at-pos start) v))
                                    (intonaco-good-parts-check-form form)))))))))))

(defun intonaco-good-parts-files (root)
  "The files of Intonaco under ROOT that keep to the good parts.
All of them but the tests and tools/logo.el, which is a little numeric program
that draws on a vector, with its own random numbers."
  (append (list (expand-file-name "early-init.el" root)
                (expand-file-name "init.el" root))
          (directory-files (expand-file-name "lisp" root) t "\\.el\\'")
          (seq-remove (lambda (f) (string-suffix-p "/logo.el" f))
                      (directory-files (expand-file-name "tools" root) t "\\.el\\'"))))

(defun intonaco-good-parts-check (root)
  "All the violations in Intonaco under ROOT: nil if it keeps to the good parts."
  (let ((default-directory (file-name-as-directory (expand-file-name root))))
    (seq-mapcat #'intonaco-good-parts-check-file (intonaco-good-parts-files default-directory))))

(provide 'good-parts)
;;; good-parts.el ends here
