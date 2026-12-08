;;; early-init.el --- Before the first frame  -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs reads this file before it draws anything, and before init.el.
;; Only what must happen that early belongs here:
;;
;; - plenty of memory during startup, so that it is fast;
;; - bars and menus removed before they appear, rather than afterwards;
;; - configuration (this repository, which may be read-only in the Nix
;;   store) kept apart from state (the files Emacs writes while you use
;;   it: history, backups, caches).
;;
;; For beginners: the first line of every file says `lexical-binding: t'.
;; It means that the names introduced by `let' and by parameters hold
;; only inside the text that encloses them, as in Racket.  Without that
;; line Emacs would use the old rule, dynamic binding.  The same subject
;; comes back in libro/07-leggere.org.

;;; Code:

;; `setq' assigns a value to a variable: (setq name value name value ...).
;; During startup the garbage collector must not interrupt: `intonaco-base'
;; brings it back to normal once startup is over.
(setq gc-cons-threshold most-positive-fixnum
      gc-cons-percentage 0.6)

;; `defvar' declares a variable, and does not change it if it is already
;; there: a configuration built on Intonaco may set it first, to keep its
;; own state.  The string after the value is its documentation: C-h v
;; intonaco-state-dir shows it.
(defvar intonaco-state-dir
  (file-name-as-directory
   (expand-file-name "intonaco"
                     ;; `or' returns the first non-nil value: the
                     ;; environment variable if set, else the default.
                     (or (getenv "XDG_STATE_HOME") "~/.local/state")))
  "Where Intonaco writes its state: history, harpoon, notebooks, caches.
The configuration may be read-only; this directory may not.")
(make-directory intonaco-state-dir t)

;; Natively compiled code goes with the state, not next to the configuration.
;; `fboundp' asks whether a function exists: Emacs builds without native
;; compilation have neither this function nor the feature.
(when (and (fboundp 'startup-redirect-eln-cache)
           (featurep 'native-compile))
  (startup-redirect-eln-cache
   (expand-file-name "eln-cache/" intonaco-state-dir)))

;; Packages are set up by `intonaco-base' (Nix, or package.el).
(setq package-enable-at-startup nil)

;; A bare interface from the first frame on.  `push' puts an element at
;; the head of a list; the quote in front of (menu-bar-lines . 0) says
;; "this is data, not a call": it is `quote'.
(push '(menu-bar-lines . 0) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(vertical-scroll-bars) default-frame-alist)
(setq inhibit-startup-screen t
      inhibit-startup-echo-area-message user-login-name
      initial-scratch-message nil
      frame-inhibit-implied-resize t)

;;; early-init.el ends here
