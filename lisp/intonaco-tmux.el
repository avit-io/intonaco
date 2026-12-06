;;; intonaco-tmux.el --- A bridge to tmux  -*- lexical-binding: t; -*-

;;; Commentary:
;; tmux remains the manager of sessions and windows; Emacs does not play
;; multiplexer.  This module talks to it in three ways:
;;
;; - `intonaco-tmux-sessionizer'  opens the sessionizer in a popup
;;                                 (Primeagen's C-f)
;; - `intonaco-tmux-window'       a new tmux window at the project root
;; - `intonaco-tmux-send'         sends the region or the line to a pane
;;                                 (REPL, tests, server)
;;
;; and `intonaco-tmux-clipboard-mode' copies to the system clipboard
;; through OSC 52, even from `emacs -nw' inside tmux.
;;
;; Convention: the Emacs daemon has the same name as the tmux session
;; (`intonaco-sessionizer' starts it that way), so `daemonp' tells which
;; session this Emacs belongs to.
;;
;; A library: loading it changes nothing.  The arguments for tmux are
;; built by pure functions, tested without tmux.
;;
;; For beginners -- what reading this file teaches:
;;
;; - `call-process' runs an external program.  With destination t the
;;   output lands in the current buffer (here a temporary one, which we
;;   then read); with 0 Emacs does not wait for it to finish.
;; - `intonaco-tmux-run-function' is a variable holding a function:
;;   whoever calls tmux goes through it, and the tests put a fake
;;   function there that records the calls.  Functions are values, as in
;;   Racket; `funcall' calls the one held in a variable.
;; - `define-minor-mode' writes in one go the mode's variable, the
;;   function that turns it on and off, and its documentation.  The body
;;   runs at every change of state.
;; - `interactive' turns a function into a command, callable with M-x or
;;   from a key; its list says how to ask for the arguments.

;;; Code:

(require 'project)
(require 'subr-x)

(defgroup intonaco-tmux nil
  "Integration with tmux."
  :group 'external
  :prefix "intonaco-tmux-")

(defcustom intonaco-tmux-program "tmux"
  "The tmux executable."
  :type 'string)

(defcustom intonaco-tmux-sessionizer "intonaco-sessionizer"
  "Command that picks a project and opens or reaches its session."
  :type 'string)

(defcustom intonaco-tmux-popup '("-w" "80%" "-h" "60%")
  "Size options for `display-popup'."
  :type '(repeat string))

(defcustom intonaco-tmux-target ":shell"
  "Default pane for `intonaco-tmux-send'.
If it starts with \":\" it is a window of this Emacs's session:
\":shell\" is the one the sessionizer opens next to the editor."
  :type 'string)

(defvar intonaco-tmux-run-function #'intonaco-tmux--run
  "Function (ARGUMENTS &optional ASYNC) that runs tmux.
Tests replace it.")

;;;; Context

(defun intonaco-tmux-active-p ()
  "Non-nil if this Emacs runs inside tmux."
  (and (getenv "TMUX") t))

(defun intonaco-tmux-session ()
  "Name of this Emacs's tmux session, if known."
  (cond ((stringp (daemonp)) (daemonp))
        ((intonaco-tmux-active-p)
         (funcall intonaco-tmux-run-function
                  '("display-message" "-p" "#S")))))

(defun intonaco-tmux--root ()
  "Root of the current project, or the buffer's directory."
  (expand-file-name
   (if-let ((project (project-current nil)))
       (project-root project)
     default-directory)))

;;;; Arguments (pure functions)

(defun intonaco-tmux--sessionizer-arguments ()
  "Arguments that open the sessionizer in a popup."
  `("display-popup" "-E" ,@intonaco-tmux-popup ,intonaco-tmux-sessionizer))

(defun intonaco-tmux--window-arguments (directory &optional command)
  "Arguments for a new window in DIRECTORY running COMMAND."
  `("new-window" "-c" ,directory ,@(and command (list command))))

(defun intonaco-tmux--full-target (target session)
  "TARGET with SESSION in front, if it is relative (\":N\")."
  (if (and session (string-prefix-p ":" target))
      (concat session target)
    target))

(defun intonaco-tmux--send-arguments (target text)
  "List of invocations that type TEXT into TARGET and press Enter."
  (list `("send-keys" "-t" ,target "-l" ,text)
        `("send-keys" "-t" ,target "Enter")))

(defun intonaco-tmux--osc52 (text)
  "OSC 52 sequence that puts TEXT on the terminal's clipboard."
  (format "\e]52;c;%s\a"
          (base64-encode-string (encode-coding-string text 'utf-8) t)))

;;;; Running

(defun intonaco-tmux--run (arguments &optional async)
  "Run tmux with ARGUMENTS.
If ASYNC, do not wait (popups need this).  Otherwise return the output,
or signal a readable error."
  (unless (executable-find intonaco-tmux-program)
    (user-error "Cannot find tmux"))
  (if async
      (progn (apply #'call-process intonaco-tmux-program nil 0 nil arguments)
             nil)
    (with-temp-buffer
      (let ((code (apply #'call-process intonaco-tmux-program
                         nil t nil arguments)))
        (unless (eq code 0)
          (user-error "tmux: %s" (string-trim (buffer-string))))
        (string-trim (buffer-string))))))

(defun intonaco-tmux--require ()
  "Signal a readable error unless we are inside tmux."
  (unless (intonaco-tmux-active-p)
    (user-error "This Emacs is not running inside tmux")))

;;;; Commands

;;;###autoload
(defun intonaco-tmux-sessionizer ()
  "Open the sessionizer in a tmux popup."
  (interactive)
  (intonaco-tmux--require)
  (funcall intonaco-tmux-run-function
           (intonaco-tmux--sessionizer-arguments) t))

;;;###autoload
(defun intonaco-tmux-window (&optional command)
  "Open a new tmux window at the project root.
With a prefix argument, ask for a COMMAND to run in it."
  (interactive (list (when current-prefix-arg
                       (read-shell-command "Command in the new window: "))))
  (intonaco-tmux--require)
  (funcall intonaco-tmux-run-function
           (intonaco-tmux--window-arguments (intonaco-tmux--root) command)))

;;;###autoload
(defun intonaco-tmux-send (target)
  "Send the region, or the current line, to the pane TARGET.
With a prefix argument, ask for the target."
  (interactive (list (if current-prefix-arg
                         (read-string "tmux pane: " intonaco-tmux-target)
                       intonaco-tmux-target)))
  (intonaco-tmux--require)
  (let ((text (string-trim-right
               (if (use-region-p)
                   (buffer-substring-no-properties (region-beginning) (region-end))
                 (buffer-substring-no-properties (line-beginning-position)
                                                 (line-end-position)))))
        (target (intonaco-tmux--full-target
                 target (intonaco-tmux-session))))
    (dolist (arguments (intonaco-tmux--send-arguments target text))
      (funcall intonaco-tmux-run-function arguments))
    (deactivate-mark)))

;;;; Clipboard through OSC 52

(defvar intonaco-tmux--previous-cut nil
  "`interprogram-cut-function' before `intonaco-tmux-clipboard-mode'.")

(defun intonaco-tmux-copy (text)
  "Put TEXT on the clipboard: OSC 52 in terminals, the usual way in GUI frames."
  (cond ((display-graphic-p)
         (when intonaco-tmux--previous-cut
           (funcall intonaco-tmux--previous-cut text)))
        ((not noninteractive)
         (send-string-to-terminal (intonaco-tmux--osc52 text)))))

;;;###autoload
(define-minor-mode intonaco-tmux-clipboard-mode
  "Copy to the system clipboard through OSC 52 from terminal frames.
Needs `set -g set-clipboard on' in tmux (see tmux/intonaco.conf)."
  :global t
  :group 'intonaco-tmux
  (if intonaco-tmux-clipboard-mode
      (unless (eq interprogram-cut-function #'intonaco-tmux-copy)
        (setq intonaco-tmux--previous-cut interprogram-cut-function
              interprogram-cut-function #'intonaco-tmux-copy))
    (when (eq interprogram-cut-function #'intonaco-tmux-copy)
      (setq interprogram-cut-function intonaco-tmux--previous-cut))))

(provide 'intonaco-tmux)
;;; intonaco-tmux.el ends here
