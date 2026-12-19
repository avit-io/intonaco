;;; intonaco-ponteggio.el --- Ponteggio: tiles, spaces, terminals and agents  -*- lexical-binding: t; -*-

;;; Commentary:
;; Ponteggio (github:avit-io/ponteggio) arranges the buffers one works in as tiles, keeps a
;; space for each project in a tab, opens the terminal of the project, and starts agents
;; that write code beside it, saying who waits for you.  Its guide is its site:
;; https://avit-io.github.io/ponteggio/
;;
;; This module turns it on as Intonaco wants it:
;;
;;   C-c p     the commands of Ponteggio (C-c p p a space, C-c p t the terminal, C-c p l the
;;             line to it, C-c p g an agent, C-c p n who waits): in the map of its mode, so
;;             that they are heard in a terminal too, where the other keys go to the shell
;;   the line  the tiles one sees, and who waits, in the mode line
;;   vterm     the terminal of tiles and agents: it draws better than `term'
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

;; The terminal of tiles and agents.  `ponteggio-garzone-vterm' says so if vterm is missing.
(setopt ponteggio-garzone-terminal #'ponteggio-garzone-vterm)

(keymap-set ponteggio-mode-map "C-c p" ponteggio-command-map)
(ponteggio-mode 1)

(provide 'intonaco-ponteggio)
;;; intonaco-ponteggio.el ends here
