;;; intonaco-look.el --- A bare interface  -*- lexical-binding: t; -*-

;;; Commentary:
;; Meant for the terminal: no bars, the colours of Ocra, a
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
(setq visible-cursor nil)   ; the same in a terminal, where "very visible" is blinking

;; The colours of avit-io, in Emacs.  C-c o toggles light and dark.
;; If something goes wrong we fall back on a theme shipped with Emacs:
;; `condition-case' is Lisp's try/catch.
(condition-case err
    (ocra-theme-activate (ocra-theme-variant-at-startup))
  (error
   (message "Ocra not available (%s): using modus-vivendi"
            (error-message-string err))
   (load-theme 'modus-vivendi t)))

;; The mouse is the terminal's: to select, to paste, to drag its window.  Emacs 31 takes it.
(add-hook 'emacs-startup-hook (lambda () (xterm-mouse-mode -1)))

;; What is the terminal's own to draw, the edge its cells leave and the cursor, has its colours:
;; when they are not those of Emacs, it shows.  OSC 11 and 12 set them, 111 and 112 give them back.
(defun intonaco-look--terminal-send (frame sequence)
  "Send SEQUENCE to the terminal of FRAME, if it is in one."
  (when (frame-parameter frame 'tty)
    (send-string-to-terminal sequence (frame-terminal frame))))

(defun intonaco-look-paint-terminals (&rest _)
  "Give every terminal the background and the cursor of Emacs."
  (dolist (frame (frame-list))
    (pcase-dolist (`(,code . ,face) '((11 . default) (12 . cursor)))
      (let ((colour (face-background face frame)))
        (when (and colour (string-prefix-p "#" colour))
          (intonaco-look--terminal-send frame (format "\e]%d;%s\a" code colour)))))))

(defun intonaco-look-unpaint-terminal (frame)
  "Give the terminal of FRAME, about to go, its own colours back."
  (unless (frame-parameter frame 'parent-frame)
    (intonaco-look--terminal-send frame "\e]111\a\e]112\a")))

(add-hook 'server-after-make-frame-hook #'intonaco-look-paint-terminals)
(add-hook 'enable-theme-functions #'intonaco-look-paint-terminals)
(add-hook 'delete-frame-functions #'intonaco-look-unpaint-terminal)

;; The roles of Ocra in the classic Lisp modes, which alone do not know them.
(when (fboundp 'ocra-lisp-setup) (ocra-lisp-setup))

;; A continuous vertical border between windows in the terminal.
(unless standard-display-table
  (setq standard-display-table (make-display-table)))
(set-display-table-slot standard-display-table 'vertical-border ?│)

;; Relative numbers everywhere a line is a line: not in a terminal.
;; There the program draws a screen as wide as the terminal says, and
;; the numbers take some of it: a terminal reckons them wrong,
;; and what is drawn wraps, and stays when the screen is drawn again.
(define-globalized-minor-mode intonaco-look-line-numbers-mode display-line-numbers-mode
  (lambda ()
    (unless (or (minibufferp) (derived-mode-p 'term-mode 'eat-mode))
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

;;;; The tab bar, a status line

;; The mode line is of a window; the tab bar is of the frame.  So what is of no buffer goes
;; there, once, and not in every window: the tabs, and `global-mode-string', where Ponteggio's
;; garzoni and the clock are.

(setq tab-bar-show t
      tab-bar-tab-hints t
      tab-bar-close-button-show nil
      tab-bar-new-button-show nil
      tab-bar-format '(tab-bar-format-tabs tab-bar-separator
                       tab-bar-format-align-right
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
