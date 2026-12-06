# Commands for working on the repository without Nix. With Nix: `nix flake check`.

EMACS ?= emacs
# Ocra's palette is a data file of bottega: a clone beside this one, or OCRA=… its lisp/.
OCRA  ?= ../bottega/lisp

.PHONY: test test-lisp test-go compile logo libro

test: test-lisp test-go

test-lisp:
	$(EMACS) --batch -Q -L lisp -L $(OCRA) -l test/intonaco-test.el -f ert-run-tests-batch-and-exit

test-go:
	go vet ./...
	go test ./...

# The house libraries only: the other modules want the external packages.
compile:
	$(EMACS) --batch -Q -L lisp -L $(OCRA) --eval '(setq byte-compile-error-on-warn t)' \
	  -f batch-byte-compile lisp/intonaco-ocra.el lisp/intonaco-tmux.el lisp/intonaco-bench.el
	rm -f lisp/*.elc

# The book (libro/*.org): every example evaluated again with the whole configuration loaded, and
# what Emacs answers written under it. The test intonaco-libro-is-current checks it stays so.
libro:
	$(EMACS) --batch -Q --eval '(setq intonaco-state-dir (expand-file-name "intonaco/" (make-temp-file "state" t)))' \
	  -l early-init.el -l init.el -l tools/libro.el -f intonaco-libro-update

# The logo, stippled (tools/logo.el): the same seed, the same dots.
logo:
	$(EMACS) --batch -Q -l tools/logo.el > logo.svg
