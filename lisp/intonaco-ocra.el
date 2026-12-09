;;; intonaco-ocra.el --- The colours of Ocra as an Emacs theme  -*- lexical-binding: t; -*-

;;; Commentary:
;; Ocra is the visual system of avit-io: it lives in bottega
;; (bottega-ocra.el), and from there come the colours for the site,
;; Neovim, tmux, the terminals.  This module makes two Emacs themes out of it:
;; `ocra' (light) and `ocra-scura' (dark), named as Ocra names them.
;;
;; The idea of Ocra is that code is coloured by what the evaluator does
;; with it, not by the kind of word: a value (string, number, quoted
;; datum) is green earth, what gets applied is Prussian blue, special
;; forms and macros are bold ink, parentheses are muted.  It is the point
;; of view of eval/apply, that of garzoncello.
;;
;; For beginners -- what reading this file teaches:
;;
;; - A "face" is the way Emacs draws a piece of text: colour, background,
;;   bold.  Everything on screen has one: `default' for normal text,
;;   `font-lock-string-face' for strings, `region' for the selection.
;;   M-x describe-face tells you all about a face.
;; - A theme is a named set of face settings.  It is turned on with
;;   `enable-theme' and off with `disable-theme'.
;; - Here the colours are not written in the code: they are read from a
;;   data file of bottega (bottega-ocra.eld) with `read'.  In Lisp a data
;;   file and a code file have the same shape: lists.  It is the "code is
;;   data" of garzoncello's chapter 6, seen from the other side.
;; - The table `intonaco-ocra-faces' is data in its turn, and a function
;;   translates it into what Emacs wants.  To change a colour one changes
;;   a line of the table, not the code.
;;
;; A library: loading it only defines functions; the themes are born when
;; you call `intonaco-ocra-activate'.

;;; Code:

(require 'subr-x)

;;;; The colours: a data file of bottega

(defvar intonaco-dir)                  ; init.el's

(defun intonaco-ocra-palette ()
  "Where the palette of Ocra is: the file bottega-ocra.eld of bottega.
The package carries a copy, in ocra/; a clone finds it in a clone of
bottega beside it, or on the `load-path'."
  (seq-find #'file-readable-p
            (remq nil
                  (list (and (boundp 'intonaco-dir) intonaco-dir
                             (expand-file-name "ocra/bottega-ocra.eld" intonaco-dir))
                        (and (boundp 'intonaco-dir) intonaco-dir
                             (expand-file-name "../bottega/lisp/bottega-ocra.eld" intonaco-dir))
                        (let ((l (locate-library "bottega-ocra")))
                          (and l (expand-file-name "bottega-ocra.eld" (file-name-directory l))))))))

(defun intonaco-ocra-read (&optional file)
  "Read the palette of Ocra from FILE and return a list.
FILE is `intonaco-ocra-palette' if not given.  Each element is
\(NAME LIGHT DARK USAGE), for instance (ink \"#15130f\" \"#efe0b4\" \"Text…\")."
  (with-temp-buffer
    ;; A temporary buffer: filled with the file, read, gone.
    (insert-file-contents
     (or file (intonaco-ocra-palette) (error "Ocra: no palette (bottega-ocra.eld) found")))
    ;; `read' turns the text into a Lisp list: the same reader Emacs uses
    ;; for code.
    (read (current-buffer))))

(defvar intonaco-ocra-colors nil
  "The palette of Ocra, read the first time it is needed.")

(defun intonaco-ocra-color (name variant)
  "The colour NAME of Ocra in the VARIANT `light' or `dark'."
  (unless intonaco-ocra-colors
    (setq intonaco-ocra-colors (intonaco-ocra-read)))
  ;; `assq' finds, in a list of lists, the one that starts with NAME.
  (let ((row (assq name intonaco-ocra-colors)))
    (unless row
      (error "Ocra has no colour `%s'" name))
    ;; (NAME LIGHT DARK): `nth' 1 is the light one, `nth' 2 the dark one.
    (nth (if (eq variant 'light) 1 2) row)))

;;;; Which role colours which face

(defconst intonaco-ocra-faces
  ;; (FACE TEXT BACKGROUND STYLES...)
  ;; TEXT and BACKGROUND are Ocra names, or nil for "leave as it is".
  ;; The STYLES are words: bold, italic, underline, or (wave COLOUR) for
  ;; the wavy underline of errors.
  '(;; The page
    (default                         ink            surface)
    (cursor                          nil            primary)
    (region                          ink            selection)
    (secondary-selection             nil            surface-sunken)
    (highlight                       nil            surface-raised)
    (hl-line                         nil            surface-raised)
    (shadow                          ink-muted      nil)
    (fringe                          ink-muted      surface)
    (vertical-border                 syn-paren      nil)
    (line-number                     syn-paren      surface)
    (line-number-current-line        ink            surface      bold)
    (fill-column-indicator           syn-paren      nil)
    (trailing-whitespace             nil            cinabro)
    (link                            syn-apply      nil          underline)
    (minibuffer-prompt               syn-keyword    nil          bold)
    (header-line                     ink            surface-lead)
    (mode-line                       ink            surface-raised)
    (mode-line-active                ink            surface-raised)
    (mode-line-inactive              ink-muted      surface)
    (mode-line-buffer-id             ink            nil          bold)
    ;; Outcomes: always with a word next to them, never colour alone
    (error                           cinabro        nil          bold)
    (warning                         syn-special    nil          bold)
    (success                         terraverde     nil          bold)
    ;; Searching: a pale green field, so search and selection do not blur
    (isearch                         on-primary     primary      bold)
    (lazy-highlight                  ink            search)
    (match                           ink            search)
    (show-paren-match                ink            surface-sunken bold)
    (show-paren-mismatch             on-primary     cinabro      bold)
    ;; Code, according to eval/apply
    (font-lock-comment-face          syn-comment    nil          italic)
    (font-lock-comment-delimiter-face syn-comment   nil          italic)
    (font-lock-doc-face              syn-comment    nil          italic)
    (font-lock-string-face           syn-value      nil)
    (font-lock-constant-face         syn-value      nil)
    (font-lock-number-face           syn-value      nil)
    (font-lock-keyword-face          syn-keyword    nil          bold)
    (font-lock-builtin-face          syn-keyword    nil          bold)
    (font-lock-function-name-face    syn-apply      nil          bold)
    (font-lock-function-call-face    syn-apply      nil)
    (font-lock-variable-name-face    ink            nil          bold)
    (font-lock-variable-use-face     ink            nil)
    (font-lock-property-name-face    syn-member     nil)
    (font-lock-property-use-face     syn-member     nil)
    (font-lock-type-face             syn-type       nil          italic)
    (font-lock-warning-face          syn-special    nil          bold)
    (font-lock-preprocessor-face     syn-special    nil)
    (font-lock-escape-face           syn-special    nil)
    (font-lock-negation-char-face    syn-special    nil)
    (font-lock-bracket-face          syn-paren      nil)
    (font-lock-delimiter-face        syn-paren      nil)
    (font-lock-punctuation-face      syn-paren      nil)
    ;; Completion (the place of Telescope)
    (completions-common-part         syn-apply      nil          bold)
    (completions-first-difference    syn-special    nil          bold)
    (vertico-current                 on-primary     primary)
    (orderless-match-face-0          syn-apply      nil          bold)
    (orderless-match-face-1          syn-type       nil          bold)
    (orderless-match-face-2          syn-special    nil          bold)
    (orderless-match-face-3          terraverde     nil          bold)
    (marginalia-documentation        ink-muted      nil          italic)
    (which-key-key-face              syn-apply      nil          bold)
    ;; Diagnostics, diffs, git
    (flymake-error                   nil            nil          (wave cinabro))
    (flymake-warning                 nil            nil          (wave syn-special))
    (flymake-note                    nil            nil          (wave ink-muted))
    (eglot-highlight-symbol-face     nil            surface-sunken bold)
    (diff-added                      terraverde     nil)
    (diff-removed                    cinabro        nil)
    (diff-changed                    syn-special    nil)
    (magit-section-highlight         nil            surface-raised)
    (dired-directory                 ink            nil          bold))
  "For each Emacs face, the roles of Ocra that colour it.
It is the same table Ocra keeps for Neovim (nvim-groups), with the names
of Emacs's faces.")

;;;; From the table to Emacs's specs

(defun intonaco-ocra--attributes (row variant)
  "Translate a ROW of the table into face attributes for VARIANT.
Return a plist, for instance (:foreground \"#15130f\" :weight bold)."
  ;; `pcase-let' takes the row apart, like a Racket `match': the first
  ;; element is ignored (_), then text, background and the rest.
  (pcase-let ((`(,_ ,text ,background . ,styles) row))
    (let ((color (lambda (name) (intonaco-ocra-color name variant))))
      ;; `append' glues lists together; a nil piece disappears.
      (append
       (and text       (list :foreground (funcall color text)))
       (and background (list :background (funcall color background)))
       ;; `seq-mapcat' applies the function to each style and glues the results.
       (seq-mapcat (lambda (style)
                     (pcase style
                       ('bold      (list :weight 'bold))
                       ('italic    (list :slant 'italic))
                       ('underline (list :underline t))
                       (`(wave ,name) (list :underline
                                            (list :style 'wave
                                                  :color (funcall color name))))
                       (_ (error "Unknown style: %S" style))))
                   styles)))))

(defun intonaco-ocra-specs (variant)
  "Every face spec of the theme in the VARIANT `light' or `dark'.
The result has the shape `custom-theme-set-faces' wants:
\((FACE ((t ATTRIBUTES))) ...)."
  (mapcar (lambda (row)
            ;; The backquote (`) builds a list with holes; ,x fills a
            ;; hole with the value of x.
            `(,(car row) ((t ,@(intonaco-ocra--attributes row variant)))))
          intonaco-ocra-faces))

;;;; The two themes

(defconst intonaco-ocra-themes
  '((light . ocra) (dark . ocra-scura))
  "Variant → name of the theme, as Ocra names them.")

(defun intonaco-ocra--define (variant)
  "Create (or recreate) the theme of VARIANT and return its name."
  (let ((theme (alist-get variant intonaco-ocra-themes)))
    ;; These three calls are what the `deftheme' macro does for us when
    ;; the name is written in the code; here the name is a value.
    (custom-declare-theme theme (custom-make-theme-feature theme)
                          (format "Ocra %s, from bottega/ocra." variant))
    ;; `apply' calls the function with the elements of the list as
    ;; arguments: (f theme s1 s2 ...) instead of (f theme (s1 s2 ...)).
    (apply #'custom-theme-set-faces theme (intonaco-ocra-specs variant))
    (provide-theme theme)
    theme))

(defvar intonaco-ocra-variant nil
  "The variant turned on: `light', `dark' or nil.")

(defun intonaco-ocra-variant-at-startup ()
  "The variant to start with: what the file ocra/mode says, or `dark'.
The file is in $XDG_STATE_HOME (usually ~/.local/state).  It is where Ocra
is kept light or dark for everything that wears it, the terminal and tmux
as well as the editors: whoever changes it writes `light' or `dark' there."
  (let ((file (expand-file-name "ocra/mode" (or (getenv "XDG_STATE_HOME")
                                                "~/.local/state"))))
    (if (and (file-readable-p file)
             (equal (string-trim (with-temp-buffer
                                   (insert-file-contents file)
                                   (buffer-string)))
                    "light"))
        'light
      'dark)))

;;;###autoload
(defun intonaco-ocra-activate (variant)
  "Turn on the Ocra theme in the VARIANT `light' or `dark'.
Turn the other themes off first, because themes in Emacs add up."
  (interactive
   (list (intern (completing-read "Ocra: " '("dark" "light") nil t))))
  (mapc #'disable-theme custom-enabled-themes)
  (enable-theme (intonaco-ocra--define variant))
  (setq intonaco-ocra-variant variant))

;;;###autoload
(defun intonaco-ocra-toggle ()
  "Switch from dark Ocra to light Ocra and back."
  (interactive)
  (intonaco-ocra-activate (if (eq intonaco-ocra-variant 'dark) 'light 'dark)))

(provide 'intonaco-ocra)
;;; intonaco-ocra.el ends here
