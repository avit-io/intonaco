;;; intonaco-ponteggio.el --- Ponteggio: agents and terminals in buffers  -*- lexical-binding: t; -*-

;;; Commentary:
;; Ponteggio (github:avit-io/ponteggio) keeps agents and terminals in Emacs buffers, each in
;; the directory where it was opened, and says who waits for you.  It says which buffer,
;; never where: the windows are Emacs's, and ours.  Its guide is its site:
;; https://avit-io.github.io/ponteggio/
;;
;; This module turns it on as Intonaco wants it:
;;
;;   C-c p     the commands of Ponteggio (C-c p t the terminal, C-c p l the line to it,
;;             C-c p g a garzone, C-c p s go to one, C-c p n who waits, C-c p e the list
;;             of them all): in the map of its
;;             mode, so that they are heard in a terminal too, where the other keys go to
;;             the shell
;;   beside    what Ponteggio shows opens on the right of the window one is in, or where a
;;             window shows it already: one rule of `display-buffer-alist'
;;   the line  how many wait for you, and where, in the mode line
;;   vterm     the terminal of agents: it draws better than `term'
;;
;; tmux stays as it is: Ponteggio lives inside the Emacs of a session, and can take its place
;; little by little.  The hooks of an agent reach Emacs as a server, and the Emacs of
;; `intonaco-session' is one.
;;
;; For beginners: a minor mode with :global t is on in every buffer, and its keymap comes
;; before the one of the buffer's major mode.  That is why C-c p reaches Ponteggio inside a
;; terminal, while C-z, a key of the global map, goes to the shell.

;;; Code:

(require 'ponteggio)

;; The terminal of agents.  `ponteggio-garzone-vterm' says so if vterm is missing.
(setopt ponteggio-garzone-terminal #'ponteggio-garzone-vterm)

;; A terminal as wide as its window: vterm keeps it at least 80 columns, and an agent beside a
;; file in a narrower window draws lines wider than it, which break.
(setopt vterm-min-window-width 20)

;; An agent beside the file one works on, not in its place.
(add-to-list 'display-buffer-alist
             '((category . ponteggio)
               (display-buffer-reuse-window display-buffer-in-direction)
               (direction . right)))

(keymap-set ponteggio-mode-map "C-c p" ponteggio-command-map)
(ponteggio-mode 1)

(provide 'intonaco-ponteggio)
;;; intonaco-ponteggio.el ends here
