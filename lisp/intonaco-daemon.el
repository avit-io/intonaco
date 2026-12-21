;;; intonaco-daemon.el --- One Emacs that stays, terminals that come and go  -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs runs as a daemon: it keeps the buffers and the processes, and a
;; terminal opens a frame on it (bin/intonaco-session).  The tabs and the
;; windows are of the frame, and go with it, while what they show stays:
;; `intonaco-daemon-mode' keeps their description, and a terminal opened
;; again finds them.  Nothing is written on disk: with Emacs it ends.
;;
;; A terminal that disappears takes its frame away without Emacs calling
;; any hook, so its description is taken before, whenever Emacs is idle.
;;
;; A library: loading it changes nothing.
;;
;; For beginners: a frame that was deleted is still a value, only not
;; "live": that is how the mode knows which descriptions wait for a
;; frame.  `window-state-get' gives the windows of a frame as data, and
;; `window-state-put' makes them again from the data.

;;; Code:

(require 'server)
(require 'seq)
(require 'tab-bar)

(defgroup intonaco-daemon nil
  "One Emacs, and the terminals that open on it."
  :group 'frames
  :prefix "intonaco-daemon-")

(defvar intonaco-daemon--seen nil
  "What each frame showed when last seen: a list of (FRAME TABS WINDOWS).
One whose FRAME is no longer live waits for a new frame.")

(defun intonaco-daemon--for-a-file-p (frame)
  "Whether FRAME was opened by emacsclient for a file, as git does.
It is there for that file only, and goes with it."
  (let ((client (frame-parameter frame 'client)))
    (and (processp client) (process-get client 'buffers) t)))

(defun intonaco-daemon--place-p (frame)
  "Whether FRAME is one to find again: of a terminal or a screen, and its own.
Not the daemon's, that nobody sees, nor one inside another, as a popup is."
  (not (or (equal (terminal-name (frame-terminal frame)) "initial_terminal")
           (frame-parameter frame 'parent-frame)
           (intonaco-daemon--for-a-file-p frame))))

(defun intonaco-daemon--describe (frame)
  "What FRAME shows, as an element of `intonaco-daemon--seen'."
  (list frame
        (frame-parameter frame 'tabs)
        (window-state-get (frame-root-window frame) t)))

(defun intonaco-daemon--waiting (seen)
  "The first of SEEN whose frame is gone, or nil."
  (seq-find (lambda (one) (not (frame-live-p (car one)))) seen))

(defun intonaco-daemon--note ()
  "See again every frame, and keep the last sight of those that are gone."
  (setq intonaco-daemon--seen
        (append (seq-map #'intonaco-daemon--describe
                         (seq-filter #'intonaco-daemon--place-p (frame-list)))
                (seq-remove (lambda (one) (frame-live-p (car one)))
                            intonaco-daemon--seen))))

(defun intonaco-daemon--give-back ()
  "Show in the selected frame, just made, what one that is gone showed."
  (let ((frame (selected-frame))
        (one (intonaco-daemon--waiting intonaco-daemon--seen)))
    (when (and one (intonaco-daemon--place-p frame))
      (set-frame-parameter frame 'tabs (nth 1 one))
      (window-state-put (nth 2 one) (frame-root-window frame) 'safe)
      ;; It is of this frame now, also if this one goes before Emacs is idle.
      (setq intonaco-daemon--seen
            (cons (cons frame (cdr one)) (remq one intonaco-daemon--seen))))))

(defun intonaco-daemon--say-where ()
  "Tell the programs Emacs starts which Emacs it is.
A shell opened here then opens its files here, with emacsclient."
  (when (and server-process (not server-use-tcp))
    (setenv "EMACS_SOCKET_NAME" (expand-file-name server-name server-socket-dir))))

(defvar intonaco-daemon--timer nil
  "The timer that looks at the frames when Emacs is idle.")

;;;###autoload
(define-minor-mode intonaco-daemon-mode
  "A terminal opened again finds the tabs and the windows it had.
What changes in the last second before a terminal is closed is lost."
  :global t
  :group 'intonaco-daemon
  (when intonaco-daemon--timer
    (cancel-timer intonaco-daemon--timer)
    (setq intonaco-daemon--timer nil))
  (if intonaco-daemon-mode
      (progn
        (setq intonaco-daemon--timer (run-with-idle-timer 1 t #'intonaco-daemon--note))
        (add-hook 'server-after-make-frame-hook #'intonaco-daemon--give-back)
        ;; The server of a daemon starts after init.el.
        (add-hook 'server-after-make-frame-hook #'intonaco-daemon--say-where))
    (remove-hook 'server-after-make-frame-hook #'intonaco-daemon--give-back)
    (remove-hook 'server-after-make-frame-hook #'intonaco-daemon--say-where)
    (setq intonaco-daemon--seen nil)))

(provide 'intonaco-daemon)
;;; intonaco-daemon.el ends here
