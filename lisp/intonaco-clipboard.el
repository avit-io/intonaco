;;; intonaco-clipboard.el --- The system clipboard from the terminal  -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs in a terminal cannot talk to the system clipboard by itself.
;; `intonaco-clipboard-mode' gives it two ways, the first that is there:
;;
;; - the commands of the system, `wl-copy' and `wl-paste': what the other
;;   programs of the terminal use too.  Copying and pasting.
;; - OSC 52, a sequence the terminal understands, even over ssh.  Copying
;;   only: a terminal does not let a program read the clipboard.
;;
;; In a graphical frame nothing changes: Emacs does it as it always did.
;;
;; A library: loading it changes nothing.
;;
;; For beginners -- what reading this file teaches:
;;
;; - `interprogram-cut-function' and `interprogram-paste-function' are
;;   variables holding a function.  Emacs calls the first whenever
;;   something enters the kill ring, and the second before yanking, to
;;   ask whether another program has put something on the clipboard.
;;   The mode puts its own there, and puts back the ones of before.
;; - The paste function answers nil when the clipboard holds what Emacs
;;   already has: otherwise every yank would add a copy to the kill ring.
;; - `define-minor-mode' writes in one go the mode's variable, the
;;   function that turns it on and off, and its documentation.  The body
;;   runs at every change of state.
;; - `call-process-region' runs a program giving it text on its input;
;;   `call-process' with destination (t nil) collects what it prints,
;;   leaving out its errors, and returns its exit code.

;;; Code:

(defgroup intonaco-clipboard nil
  "The system clipboard from terminal frames."
  :group 'killing
  :prefix "intonaco-clipboard-")

(defcustom intonaco-clipboard-copy-command '("wl-copy")
  "Program and arguments that put their input on the system clipboard."
  :type '(repeat string))

(defcustom intonaco-clipboard-paste-command '("wl-paste" "--no-newline")
  "Program and arguments that print the system clipboard."
  :type '(repeat string))

(defvar intonaco-clipboard--previous nil
  "The functions of before the mode: (CUT . PASTE), or nil when it is off.")

(defvar intonaco-clipboard--last nil
  "The text last copied or pasted through the commands.")

(defun intonaco-clipboard--osc52 (text)
  "OSC 52 sequence that puts TEXT on the terminal's clipboard."
  (format "\e]52;c;%s\a"
          (base64-encode-string (encode-coding-string text 'utf-8) t)))

(defun intonaco-clipboard--there-p (command)
  "Non-nil if the program of COMMAND can be run."
  (and command (executable-find (car command)) t))

(defun intonaco-clipboard-copy (text)
  "Put TEXT on the system clipboard."
  (cond ((display-graphic-p)
         (when (car intonaco-clipboard--previous)
           (funcall (car intonaco-clipboard--previous) text)))
        ((intonaco-clipboard--there-p intonaco-clipboard-copy-command)
         (let ((coding-system-for-write 'utf-8))
           (apply #'call-process-region text nil
                  (car intonaco-clipboard-copy-command) nil nil nil
                  (cdr intonaco-clipboard-copy-command)))
         (setq intonaco-clipboard--last text))
        ((not noninteractive)
         (send-string-to-terminal (intonaco-clipboard--osc52 text)))))

(defun intonaco-clipboard-paste ()
  "The text on the system clipboard, or nil if Emacs already has it."
  (cond ((display-graphic-p)
         (when (cdr intonaco-clipboard--previous)
           (funcall (cdr intonaco-clipboard--previous))))
        ((intonaco-clipboard--there-p intonaco-clipboard-paste-command)
         ;; Destination (t nil): what the command prints, without what it complains about.
         ;; And only if it went well: wl-paste fails when nothing is copied, and its
         ;; complaint is not text to paste.
         (let ((text (with-temp-buffer
                       (let ((coding-system-for-read 'utf-8))
                         (if (eq 0 (apply #'call-process
                                          (car intonaco-clipboard-paste-command) nil '(t nil) nil
                                          (cdr intonaco-clipboard-paste-command)))
                             (buffer-string)
                           "")))))
           (unless (or (string-empty-p text)
                       (equal text intonaco-clipboard--last))
             (setq intonaco-clipboard--last text)
             text)))))

;;;###autoload
(define-minor-mode intonaco-clipboard-mode
  "Copy to and paste from the system clipboard in terminal frames.
With the commands `intonaco-clipboard-copy-command' and
`intonaco-clipboard-paste-command' if they are there; otherwise with
OSC 52, which only copies and, inside tmux, needs `set-clipboard' on
or external."
  :global t
  :group 'intonaco-clipboard
  (if intonaco-clipboard-mode
      (unless intonaco-clipboard--previous
        (setq intonaco-clipboard--previous
              (cons interprogram-cut-function interprogram-paste-function)
              interprogram-cut-function #'intonaco-clipboard-copy
              interprogram-paste-function #'intonaco-clipboard-paste))
    (when intonaco-clipboard--previous
      (setq interprogram-cut-function (car intonaco-clipboard--previous)
            interprogram-paste-function (cdr intonaco-clipboard--previous)
            intonaco-clipboard--previous nil))))

(provide 'intonaco-clipboard)
;;; intonaco-clipboard.el ends here
