;;; intonaco-look.el --- A bare interface  -*- lexical-binding: t; -*-

;;; Commentary:
;; Meant for the terminal inside tmux: no bars, the colours of Ocra, a
;; mode line that says only what is needed.
;;
;; For beginners: the "mode line" is the line at the bottom of every
;; window.  Its content is data, the list `mode-line-format': strings
;; printed as they are, variables printed by their value, and forms
;; (:eval EXPRESSION) that Emacs evaluates each time it redraws.
;; Changing the list changes the line.

;;; Code:

;; Ocra is a package of its own (avit-io/ocra): without it Intonaco starts all the same, in a
;; theme of Emacs (below).
(require 'ocra-theme nil t)
(require 'ocra-lisp nil t)

(menu-bar-mode -1)
(when (fboundp 'tool-bar-mode) (tool-bar-mode -1))
(when (fboundp 'scroll-bar-mode) (scroll-bar-mode -1))
(blink-cursor-mode -1)

;; The colours of avit-io, in Emacs.  C-z o toggles light and dark.
;; If something goes wrong we fall back on a theme shipped with Emacs:
;; `condition-case' is Lisp's try/catch.
(condition-case err
    (ocra-theme-activate (ocra-theme-variant-at-startup))
  (error
   (message "Ocra not available (%s): using modus-vivendi"
            (error-message-string err))
   (load-theme 'modus-vivendi t)))

;; The roles of Ocra in the classic Lisp modes, which alone do not know them.
(when (fboundp 'ocra-lisp-setup) (ocra-lisp-setup))

;; A continuous vertical border between windows in the terminal.
(unless standard-display-table
  (setq standard-display-table (make-display-table)))
(set-display-table-slot standard-display-table 'vertical-border ?│)

;; Relative numbers everywhere a line is a line: not in a terminal.
;; There the program draws a screen as wide as the terminal says, and
;; the numbers take some of it: vterm reckons them wider than they are,
;; and what is drawn wraps, and stays when the screen is drawn again.
(define-globalized-minor-mode intonaco-look-line-numbers-mode display-line-numbers-mode
  (lambda ()
    (unless (or (minibufferp) (derived-mode-p 'term-mode 'vterm-mode))
      (display-line-numbers-mode 1)))
  :group 'display-line-numbers)
(intonaco-look-line-numbers-mode 1)

;; Column 80 only where code is written:
;; `prog-mode-hook' runs in every buffer of a programming language.
(add-hook 'prog-mode-hook #'display-fill-column-indicator-mode)
(column-number-mode 1)

;;;; A short mode line

(defvar intonaco-look-segments nil
  "Functions of no arguments, each a word for the mode line, or nil.
A configuration built on Intonaco adds its own: Scalpello, the slot of
the buffer in the harpoon.")

(defun intonaco-look--segments ()
  "What `intonaco-look-segments' say, each after a space."
  (mapconcat (lambda (f) (let ((s (funcall f))) (if s (concat " " s) ""))) intonaco-look-segments ""))

(setq-default mode-line-format
              '("%e "
                mode-line-modified                ; ** if the buffer changed
                " "
                mode-line-buffer-identification   ; the buffer name
                (:eval (intonaco-look--segments))
                "  %l:%c  "                       ; line:column
                mode-name                         ; the mode: Racket, Go...
                (vc-mode vc-mode)                 ; the git branch, if any
                mode-line-misc-info))

;;;; The tab bar, a status line as tmux's

;; The mode line is of a window; the tab bar is of the frame, as the status line of tmux is of
;; the session.  So what is of no buffer goes there, once, and not in every window: the
;; session, the tabs, the directory of the selected window, and `global-mode-string', where
;; Ponteggio's garzoni and the clock are.

(defun intonaco-look-tab-bar-session ()
  "The name of the session, as tmux's #S: the daemon's, nil if Emacs is none.
Intonaco starts the daemon with the name of the tmux session."
  (when (stringp (daemonp))
    (propertize (format " %s " (daemonp)) 'face 'tab-bar-tab)))

(defun intonaco-look-tab-bar-directory ()
  "The directory of the selected window, as tmux's #{b:pane_current_path}."
  (format " %s  "
          (file-name-nondirectory
           (directory-file-name
            (buffer-local-value 'default-directory (window-buffer (selected-window)))))))

(setq tab-bar-show t
      tab-bar-tab-hints t
      tab-bar-close-button-show nil
      tab-bar-new-button-show nil
      tab-bar-format '(intonaco-look-tab-bar-session
                       tab-bar-format-tabs tab-bar-separator
                       tab-bar-format-align-right
                       intonaco-look-tab-bar-directory
                       tab-bar-format-global)
      display-time-24hr-format t
      display-time-default-load-average nil
      ;; In the tab bar, not again in the mode line of every window.
      mode-line-misc-info (seq-remove (lambda (entry) (eq (car-safe entry) 'global-mode-string))
                                      mode-line-misc-info))
(tab-bar-mode 1)
(display-time-mode 1)

(provide 'intonaco-look)
;;; intonaco-look.el ends here
