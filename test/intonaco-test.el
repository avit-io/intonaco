;;; intonaco-test.el --- Tests of the house libraries  -*- lexical-binding: t; -*-

;;; Commentary:
;; They run with no external packages.  Ocra's themes are tested in
;; avit-io/ocra.
;;   emacs --batch -L lisp -l test/intonaco-test.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'intonaco-clipboard)
(require 'intonaco-bench)
(load (expand-file-name "../tools/good-parts.el" (file-name-directory (or load-file-name buffer-file-name))) nil t)

(defconst intonaco-test--root
  (expand-file-name ".." (file-name-directory (or load-file-name buffer-file-name)))
  "The repository: this file is in its test/.")

;;;; The daemon

(defun intonaco-test--eval (socket form)
  "What the daemon at SOCKET answers to FORM, or nil if it does not answer."
  (with-temp-buffer
    (when (equal (call-process (expand-file-name "emacsclient" invocation-directory) nil '(t nil) nil
                               "-s" socket "--eval" (prin1-to-string form))
                 0)
      (car (read-from-string (buffer-string))))))

(defun intonaco-test--until (question)
  "Ask QUESTION until it says yes, for ten seconds at most."
  (seq-some (lambda (_) (or (funcall question) (progn (sleep-for 0.1) nil)))
            (number-sequence 1 100)))

(defun intonaco-test--terminal (socket columns &rest files)
  "A terminal COLUMNS wide with a frame on the daemon at SOCKET, on FILES."
  (let* ((process-environment (cons "TERM=vt100" process-environment))
         (terminal (make-process :name "terminal" :connection-type 'pty :noquery t
                                 :command `("sh" "-c" ,(format "stty rows 30 cols %d; exec \"$@\"" columns)
                                            "sh" ,(expand-file-name "emacsclient" invocation-directory)
                                            "-s" ,socket "-t" ,@files))))
    (should (intonaco-test--until
             (lambda () (equal (intonaco-test--eval socket '(length (frame-list))) 2))))
    terminal))

(defun intonaco-test--shown (socket)
  "The tabs, and the windows with their widths, of the terminal at SOCKET."
  (intonaco-test--eval
   socket
   '(let ((frame (seq-find (lambda (frame) (frame-parameter frame 'tty)) (frame-list))))
      (list (seq-map (lambda (tab) (alist-get 'name (cdr tab))) (funcall tab-bar-tabs-function frame))
            (seq-map (lambda (window) (cons (buffer-name (window-buffer window)) (window-total-width window)))
                     (window-list frame 'no-minibuffer (frame-first-window frame)))))))

(defun intonaco-test--close (socket terminal)
  "Let the daemon at SOCKET see its frames, then make TERMINAL disappear."
  (intonaco-test--eval socket '(progn (intonaco-daemon--note) t))
  (delete-process terminal)
  (should (intonaco-test--until
           (lambda () (equal (intonaco-test--eval socket '(length (frame-list))) 1)))))

(ert-deftest intonaco-daemon-gives-a-terminal-its-tabs-back ()
  "A terminal opened again finds the tabs and the windows; one for a file takes none."
  (let* ((directory (make-temp-file "daemon" t))
         (socket (expand-file-name "s" directory))
         (daemon (make-process :name "daemon" :noquery t :buffer nil
                               :command (list (expand-file-name invocation-name invocation-directory)
                                              (concat "--fg-daemon=" socket) "-Q"
                                              "-L" (expand-file-name "lisp" intonaco-test--root)
                                              "-l" "intonaco-daemon" "--eval" "(intonaco-daemon-mode 1)"))))
    (unwind-protect
        (progn
          (should (intonaco-test--until (lambda () (intonaco-test--eval socket t))))
          (let ((first (intonaco-test--terminal socket 120)))
            (intonaco-test--eval
             socket '(with-selected-frame (seq-find (lambda (frame) (frame-parameter frame 'tty)) (frame-list))
                       (tab-bar-rename-tab "issue")
                       (tab-bar-new-tab)
                       (tab-bar-rename-tab "notes")
                       (switch-to-buffer (get-buffer-create "left"))
                       (set-window-buffer (split-window-right 40) (get-buffer-create "right"))
                       t))
            (let ((shown (intonaco-test--shown socket)))
              (should (equal shown '(("issue" "notes") (("left" . 40) ("right" . 80)))))
              (intonaco-test--close socket first)
              ;; git, meanwhile, opens a file from a shell of its own.
              (let ((git (intonaco-test--terminal socket 120 (expand-file-name "message" directory))))
                (should (equal (length (car (intonaco-test--shown socket))) 1))
                (intonaco-test--close socket git))
              (let ((again (intonaco-test--terminal socket 120)))
                (should (equal (intonaco-test--shown socket) shown))
                (should (equal (intonaco-test--eval socket '(getenv "EMACS_SOCKET_NAME")) socket))
                (intonaco-test--close socket again)))
            ;; In a narrower terminal the windows keep their proportion, and its width is its own.
            (intonaco-test--terminal socket 60)
            (should (equal (intonaco-test--shown socket)
                           '(("issue" "notes") (("left" . 20) ("right" . 40)))))))
      (delete-process daemon)
      (delete-directory directory t))))

;;;; Clipboard

(ert-deftest intonaco-clipboard-osc52 ()
  (should (equal (intonaco-clipboard--osc52 "ciao") "\e]52;c;Y2lhbw==\a"))
  (should (equal (intonaco-clipboard--osc52 "è") "\e]52;c;w6g=\a")))

(ert-deftest intonaco-clipboard-mode-is-reversible ()
  (let ((interprogram-cut-function #'ignore)
        (interprogram-paste-function #'always)
        (intonaco-clipboard--previous nil)
        (intonaco-clipboard-mode nil))
    (intonaco-clipboard-mode 1)
    (intonaco-clipboard-mode 1)          ; twice: the ones of before are not lost
    (should (eq interprogram-cut-function #'intonaco-clipboard-copy))
    (should (eq interprogram-paste-function #'intonaco-clipboard-paste))
    (should (equal intonaco-clipboard--previous '(ignore . always)))
    (intonaco-clipboard-mode -1)
    (should (eq interprogram-cut-function #'ignore))
    (should (eq interprogram-paste-function #'always))))

(ert-deftest intonaco-clipboard-goes-through-the-commands ()
  "With the commands there, copying and pasting go through them.
A file stands for the system clipboard."
  (let* ((board (make-temp-file "clipboard"))
         (intonaco-clipboard-copy-command (list "sh" "-c" (format "cat > %s" board)))
         (intonaco-clipboard-paste-command (list "cat" board))
         (intonaco-clipboard--last nil))
    (intonaco-clipboard-copy "perché no")
    (should (equal (with-temp-buffer (insert-file-contents board) (buffer-string))
                   "perché no"))
    ;; What Emacs has just copied is not offered back to it.
    (should (equal (intonaco-clipboard-paste) nil))
    ;; What another program puts there is, and once only.
    (write-region "da fuori" nil board nil 'silent)
    (should (equal (intonaco-clipboard-paste) "da fuori"))
    (should (equal (intonaco-clipboard-paste) nil))
    (delete-file board)))

(ert-deftest intonaco-clipboard-does-not-paste-a-complaint ()
  "A paste command that fails, or prints nothing, gives nothing to paste."
  (let ((intonaco-clipboard--last nil))
    (let ((intonaco-clipboard-paste-command '("sh" "-c" "echo Nothing is copied >&2; exit 1")))
      (should (equal (intonaco-clipboard-paste) nil)))
    (let ((intonaco-clipboard-paste-command '("sh" "-c" "echo stdout too; exit 1")))
      (should (equal (intonaco-clipboard-paste) nil)))
    (let ((intonaco-clipboard-paste-command '("true")))
      (should (equal (intonaco-clipboard-paste) nil)))))

(ert-deftest intonaco-clipboard-without-the-commands ()
  "Without the commands there is nothing to paste, and copying does not fail."
  (let ((intonaco-clipboard-copy-command '("no-such-command-here"))
        (intonaco-clipboard-paste-command '("no-such-command-here")))
    (should (equal (intonaco-clipboard-paste) nil))
    (should (equal (intonaco-clipboard-copy "x") nil))))

;;;; Bench

(defconst intonaco-test--workshops
  '((garzoncello :marker "libro/garzoncello.scrbl")
    (bottega     :marker "lisp/bottega-check.el")))

(ert-deftest intonaco-bench-recognizes-the-workshop ()
  (let ((root (file-name-as-directory (make-temp-file "bench-" t))))
    (unwind-protect
        (progn
          (should-not (intonaco-bench--recognize root intonaco-test--workshops))
          (make-directory (expand-file-name "lisp" root) t)
          (write-region "" nil (expand-file-name "lisp/bottega-check.el" root))
          (should (eq (car (intonaco-bench--recognize root intonaco-test--workshops))
                      'bottega)))
      (delete-directory root t))))

(ert-deftest intonaco-bench-command ()
  (should (equal (intonaco-bench--command '("t" "make test") nil "/p/")
                 "make test"))
  (should (equal (intonaco-bench--command '("c" "make check M=%f") "/p/book/a b.bot" "/p/")
                 "make check M=book/a\\ b.bot"))
  (should-error (intonaco-bench--command '("c" "make check M=%f") nil "/p/")
                :type 'user-error)
  (should (equal (intonaco-bench--command '("t" "make test") nil "/p/"
                                           "nix develop --command sh -c %s")
                 "nix develop --command sh -c make\\ test")))

(ert-deftest intonaco-bench-needs-nix ()
  (let ((root (file-name-as-directory (make-temp-file "bench-" t))))
    (unwind-protect
        (progn
          (should-not (intonaco-bench--needs-nix-p root nil))
          (write-region "" nil (expand-file-name "flake.nix" root))
          (should (intonaco-bench--needs-nix-p root '("HOME=/h")))
          (should-not (intonaco-bench--needs-nix-p root '("IN_NIX_SHELL=impure"))))
      (delete-directory root t))))

(ert-deftest intonaco-bench-the-workshops-of-avit-io ()
  "The default recipes are well formed."
  (dolist (entry intonaco-bench-workshops)
    (should (stringp (plist-get (cdr entry) :marker)))
    (should (stringp (plist-get (cdr entry) :lang)))
    (dolist (recipe (plist-get (cdr entry) :recipes))
      (should (stringp (nth 0 recipe)))
      (should (stringp (nth 1 recipe)))
      (should (memq (nth 2 recipe) '(nil compile comint))))))

;;;; The base alone

(ert-deftest intonaco-starts-alone ()
  "The whole configuration loads in a clean Emacs, without bottega and without Scalpello.
It needs the packages: the check of the flake runs it with the Emacs that has them.
The packages must be activated too, not only found: the modes are on and the
autoloaded commands are known."
  (skip-unless (locate-library "vertico"))
  (let* ((root intonaco-test--root)
         (state (make-temp-file "state" t))
         ;; A directory of projects, with one never visited, in the settings of the machine:
         ;; Emacs knows it from the start.
         (projects (make-temp-file "projects" t))
         (_ (make-directory (expand-file-name "a/.git" projects) t))
         (config (make-temp-file "config" t))
         (_ (make-directory (expand-file-name "intonaco" config)))
         (_ (write-region (format "(setq intonaco-project-dirs '(%S))" projects) nil
                          (expand-file-name "intonaco/settings.el" config)))
         (out (with-temp-buffer
                (list (let ((process-environment (cons (concat "XDG_CONFIG_HOME=" config)
                                                       process-environment)))
                        (call-process (expand-file-name invocation-name invocation-directory) nil t nil
                                    "--batch" "-Q"
                                    "--eval" (format "(setq intonaco-state-dir %S)" (file-name-as-directory state))
                                    ;; The grammars Nix brings: the configuration must not hide them.
                                    "--eval" "(setq treesit-extra-load-path '(\"/grammars/\"))"
                                    "-l" (expand-file-name "early-init.el" root)
                                    "-l" (expand-file-name "init.el" root)
                                    "--eval" "(princ (list (featurep 'intonaco-keys) (featurep 'bottega) (keymap-lookup nil \"C-c r\") (keymap-lookup nil \"C-x p g\") (keymap-lookup nil \"C-z\") (keymap-lookup nil \"C-c p t\") ponteggio-mode ponteggio-garzone-terminal (and (locate-library \"eat\") t) vertico-mode marginalia-mode global-corfu-mode (fboundp 'consult-buffer) (and (member \"/grammars/\" treesit-extra-load-path) t) (and (require 'sinopia nil t) t) (with-temp-buffer (text-mode) (and display-line-numbers t)) (progn (require 'term) (with-temp-buffer (term-mode) display-line-numbers)) (progn (require 'eat) (with-temp-buffer (eat-mode) display-line-numbers)) tab-bar-mode (and (memq 'tab-bar-format-global tab-bar-format) (not (seq-some (lambda (entry) (eq (car-safe entry) 'global-mode-string)) mode-line-misc-info))) (length (project-known-project-roots)) (and (assq 'project-find-file project-switch-commands) t) (nth 2 (assq 'ponteggio-garzone project-switch-commands)) (nth 2 (assq 'ponteggio-terminal project-switch-commands))))"))
                      (buffer-string)))))
    (delete-directory state t)
    (delete-directory projects t)
    (delete-directory config t)
    (should (equal (car out) 0))
    (should (string-suffix-p "(t nil intonaco-bench-recipe consult-ripgrep nil ponteggio-terminal t ponteggio-garzone-eat t t t t t t t t nil nil t t 1 t 97 116)" (string-trim (cadr out))))))

;;;; The environment of a file

(defvar intonaco-packages-from-nix)

(defun intonaco-test--code ()
  "Load `intonaco-code', with the packages there are."
  (let ((intonaco-packages-from-nix t))
    (require 'use-package)
    (require 'intonaco-look)
    (require 'intonaco-code)))

(ert-deftest intonaco-code-gives-the-environment-before-the-hooks ()
  "What starts in the hook of a mode, a checker or a server, has the environment."
  (skip-unless (locate-library "envrc"))
  (require 'envrc)
  (intonaco-test--code)
  (let* ((seen nil)
         (look (lambda () (setq seen envrc-mode)))
         ;; Any program that is there: with no .envrc it is only looked for.
         (envrc-direnv-executable invocation-name)
         (exec-path (cons invocation-directory exec-path)))
    (envrc-global-mode 1)
    (add-hook 'text-mode-hook look)
    (unwind-protect
        (with-temp-buffer
          (text-mode)
          (should (equal seen t))
          (should (equal (intonaco-code-envrc-missing) nil))
          (setq-local envrc--status 'denied)
          (should (equal (intonaco-code-envrc-missing) "envrc: denied")))
      (remove-hook 'text-mode-hook look)
      (envrc-global-mode -1))
    (should-not (memq 'envrc-global-mode-enable-in-buffer change-major-mode-after-body-hook))))

(ert-deftest intonaco-code-gives-each-envrc-its-racket ()
  "A file has the Racket of the nearest .envrc; with none, the common one."
  (skip-unless (locate-library "racket-mode"))
  (require 'racket-back-end)
  (intonaco-test--code)
  (let* ((racket-back-end-configurations nil)
         (project (file-name-as-directory (make-temp-file "racket" t)))
         (default-directory (expand-file-name "chapter1/" project)))
    (make-directory default-directory)
    (unwind-protect
        (progn
          (intonaco-code-racket-of-envrc)
          (should (equal (racket-back-end-name) "/"))
          (write-region "" nil (expand-file-name ".envrc" project))
          (intonaco-code-racket-of-envrc)
          (should (equal (racket-back-end-name) project)))
      (delete-directory project t))))

;;;; The garzoni and the tabs

(ert-deftest intonaco-ponteggio-says-how-a-garzone-is ()
  "Its mode line has the mark of its state after the name; other buffers have none."
  (skip-unless (locate-library "ponteggio"))
  (require 'intonaco-look)
  (require 'intonaco-ponteggio)
  (should (memq #'intonaco-ponteggio-mark intonaco-look-segments))
  (with-temp-buffer
    (should (equal (intonaco-ponteggio-mark) nil))
    (ponteggio-pontata-mark (ponteggio-garzone-new 'claude "/w/" '(terminal)))
    (should (equal (seq-map (lambda (state)
                              (ponteggio-state-set (current-buffer) state)
                              (intonaco-ponteggio-mark))
                            '((idle) (working) (waiting "Bash") (gone)))
                   '(nil "*" "!" "~")))))

(ert-deftest intonaco-ponteggio-line-is-before-the-clock ()
  "The bar says who waits, and then the time: the clock is at the edge, and stays there."
  (skip-unless (locate-library "ponteggio"))
  (require 'intonaco-ponteggio)
  ;; Without a screen Emacs draws no line: its pieces are read here, as it does.
  (let ((bar (lambda ()
               (string-trim
                (mapconcat (lambda (piece)
                             (pcase piece
                               (`(:eval ,form) (eval form t))
                               ((pred stringp) piece)
                               (_ (symbol-value piece))))
                           global-mode-string ""))))
        (display-time-string "16:25"))
    (cl-letf (((symbol-function 'ponteggio-snapshot-line) (lambda (_) "! 1 • 2")))
      (should (equal (funcall bar) "! 1 • 2 16:25")))
    (cl-letf (((symbol-function 'ponteggio-snapshot-line) (lambda (_) "")))
      (should (equal (funcall bar) "16:25")))))

(ert-deftest intonaco-ponteggio-goes-to-the-tab-of-a-garzone ()
  "One goes to a garzone in the tab that shows it, and the tab one leaves is as it was.
One that no tab shows opens here, and makes no tab."
  (skip-unless (locate-library "ponteggio"))
  (require 'intonaco-ponteggio)
  (let ((shown (lambda () (seq-map (lambda (window) (buffer-name (window-buffer window)))
                                   (window-list nil 'no (frame-first-window))))))
    (switch-to-buffer "*file*")
    (delete-other-windows)
    (select-window (split-window-right))
    (switch-to-buffer "*notes*")
    (get-buffer-create "*in no tab*")
    (tab-bar-new-tab)
    (delete-other-windows)
    (switch-to-buffer "*garzone*")
    (tab-bar-select-tab 1)
    (unwind-protect
        (progn
          (ponteggio-go "*garzone*")
          (should (equal (funcall shown) '("*garzone*")))
          (tab-bar-select-tab 1)
          (should (equal (funcall shown) '("*file*" "*notes*")))
          (ponteggio-go "*in no tab*")
          (should (equal (funcall shown) '("*file*" "*in no tab*")))
          (should (equal (length (tab-bar-tabs)) 2)))
      (tab-bar-close-other-tabs)
      (delete-other-windows)
      (seq-do #'kill-buffer '("*file*" "*notes*" "*garzone*" "*in no tab*")))))

;;;; The good parts

(ert-deftest intonaco-keeps-to-the-good-parts ()
  "Intonaco is written in the subset of Emacs Lisp of tools/good-parts.el.
Lexical binding everywhere, no local name assigned again, no destructive
functions; the reasons are in libro/10-parti-buone.org."
  (should (equal (intonaco-good-parts-check intonaco-test--root) nil)))

(ert-deftest intonaco-good-parts-sees-the-bad-parts ()
  "The check finds what it has to find, and only that."
  (should (equal (intonaco-good-parts-check-form
                  '(defun squares (xs)
                     (let ((acc nil))
                       (dolist (x xs) (push (* x x) acc))
                       (nreverse acc))))
                 '("push assigns the local name `acc' again"
                   "nreverse: destructive: use `reverse'")))
  ;; A global variable of Emacs may be set: that is configuration.
  (should (equal (intonaco-good-parts-check-form '(setq fill-column 80)) nil))
  ;; A name bound inside does not hide one assigned outside it, and quoted data is data.
  (should (equal (intonaco-good-parts-check-form
                  '(defun f (n) (let ((m 1)) (setq n m)) '(nconc)))
                 '("setq assigns the local name `n' again")))
  (should (equal (intonaco-good-parts-check-form '(mapcar #'nreverse lists))
                 '("#'nreverse: destructive: use `reverse'"))))

;;;; The book

(ert-deftest intonaco-libro-is-current ()
  "The answers written in the book (libro/*.org) are what Intonaco answers now.
The examples are evaluated again in a clean Emacs with the whole configuration
loaded (tools/libro.el); `make libro' writes them back after a change."
  (skip-unless (locate-library "vertico"))
  (let* ((root intonaco-test--root)
         (state (make-temp-file "state" t))
         (out (with-temp-buffer
                (list (call-process (expand-file-name invocation-name invocation-directory) nil t nil
                                    "--batch" "-Q"
                                    ;; the book shows the name of this directory: as in real use
                                    "--eval" (format "(setq intonaco-state-dir %S)"
                                                     (file-name-as-directory (expand-file-name "intonaco" state)))
                                    "-l" (expand-file-name "early-init.el" root)
                                    "-l" (expand-file-name "init.el" root)
                                    "-l" (expand-file-name "tools/libro.el" root)
                                    "-f" "intonaco-libro-check")
                      (buffer-string)))))
    (delete-directory state t)
    (should (equal out (list 0 (cadr out))))
    (should (string-match-p "the book is current" (cadr out)))))

(provide 'intonaco-test)
;;; intonaco-test.el ends here
