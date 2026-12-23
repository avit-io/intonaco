;;; intonaco-ponteggio.el --- Ponteggio: agents and terminals in buffers  -*- lexical-binding: t; -*-

;;; Commentary:
;; Ponteggio (github:avit-io/ponteggio) keeps agents and terminals in Emacs buffers, each in
;; the directory where it was opened, and says who waits for you.  It says which buffer,
;; never where: the windows are Emacs's, and ours.  Its guide is its site:
;; https://avit-io.github.io/ponteggio/
;;
;; This module turns it on as Intonaco wants it:
;;
;;   C-c p     the commands of Ponteggio (C-c p t the terminal, C-c p s the line to it,
;;             C-c p g a garzone, C-c p b go to one, C-c p n who waits, C-c p l the list
;;             of them all): in the map of its
;;             mode, so that they are heard in a terminal too, where the other keys go to
;;             the shell
;;   the line  how many wait for you, « ! 1 », and how many have finished and you have not
;;             seen, « • 2 », in the tab bar, before the clock
;;   the mark  how a garzone is, after its name in its mode line: ! it waits for you, * it
;;             works, ~ it is gone, and nothing when it is idle
;;   eat       the terminal of agents, all in Lisp: it draws better than `term'
;;
;; The hooks of an agent reach Emacs as a server, and the Emacs of `intonaco-session' is one.
;;
;; For beginners: a minor mode with :global t is on in every buffer, and its keymap comes
;; before the one of the buffer's major mode.  That is why C-c p reaches Ponteggio inside a
;; terminal too.

;;; Code:

(require 'ponteggio)
(require 'intonaco-look)

;; The terminal of agents.  `ponteggio-garzone-eat' says so if eat is missing.
(setopt ponteggio-garzone-terminal #'ponteggio-garzone-eat)

(keymap-set ponteggio-mode-map "C-c p" ponteggio-command-map)
(ponteggio-mode 1)

;; Ponteggio adds its line after what is there, and what is there is the clock.  The bar is
;; aligned to the right: with the clock last, a line that comes and goes does not move it.
(setq global-mode-string
      (append (remove 'display-time-string global-mode-string) '(display-time-string)))

;; C-x p p asks what to do in the project one chose: beside what Emacs offers, an agent or the
;; terminal there.  The agent is on a, because g is the search.
(with-eval-after-load 'project
  (add-to-list 'project-switch-commands '(ponteggio-garzone "Garzone" ?a) t)
  (add-to-list 'project-switch-commands '(ponteggio-terminal "Terminal" ?t) t))

;; Going to a garzone is going where it is: the window that shows it, in its tab.  Emacs looks
;; in the current tab only, and would show it a second time over what one has here.  One that
;; is in no tab opens here, as Ponteggio does.
(defun intonaco-ponteggio-in-a-tab-p (buffer &rest _)
  "Whether a tab of this frame shows BUFFER."
  (and (tab-bar-get-buffer-tab buffer) t))

(add-to-list 'display-buffer-alist
             '((and (category . ponteggio) intonaco-ponteggio-in-a-tab-p)
               display-buffer-in-tab
               (reusable-frames . this)))

;; The mode line of Intonaco does not say the minor modes, and the mark is in the name of one.
(defun intonaco-ponteggio-mark ()
  "The mark of the state of the garzone in the buffer, or nil if it has none to say."
  (let ((mark (ponteggio-state-mark ponteggio-buffer-state)))
    (and (not (string-empty-p mark)) mark)))

(add-to-list 'intonaco-look-segments #'intonaco-ponteggio-mark)

(provide 'intonaco-ponteggio)
;;; intonaco-ponteggio.el ends here
