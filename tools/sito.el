;;; sito.el --- The book, as a site  -*- lexical-binding: t; -*-

;;; Commentary:
;; The site is the book (libro/*.org), one page a chapter, written by Org's own HTML export.
;; Nothing is evaluated here: the answers under the examples are the ones in the files, which
;; tools/libro.el writes and the tests check.  The colours are Ocra's (ocra.css, from bottega),
;; and site/style.css only says where things go.
;;
;;   emacs --batch -Q -l tools/sito.el -f intonaco-sito-build      (make site)
;;
;; It writes into _build/intonaco: libro/README.org is index.html.

;;; Code:

(require 'ox-html)

(defconst intonaco-sito-root
  (expand-file-name "../" (file-name-directory (or load-file-name buffer-file-name)))
  "The repository.")

(defconst intonaco-sito-dest
  (expand-file-name "_build/intonaco/" intonaco-sito-root)
  "Where the site is written.")

(defconst intonaco-sito-head
  (concat "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n"
          "<link rel=\"stylesheet\" href=\"ocra.css\">\n"
          "<link rel=\"stylesheet\" href=\"style.css\">")
  "What every page has in its head.")

(defconst intonaco-sito-preamble
  "<nav><a href=\"index.html\"><img src=\"logo.svg\" alt=\"\">Sotto l'intonaco</a></nav>"
  "What every page has on top: the way back to the index.")

(defun intonaco-sito--index-p (file)
  "Non-nil if FILE is the chapter that becomes the index."
  (equal (file-name-base file) "README"))

(defun intonaco-sito--page (file)
  "The name of the page of FILE, a chapter of the book."
  (concat (if (intonaco-sito--index-p file) "index" (file-name-base file)) ".html"))

(defun intonaco-sito--html (file)
  "FILE, a chapter in Org, as the text of its page."
  (with-temp-buffer
    (insert-file-contents file)
    (let ((default-directory (file-name-directory file))
          (org-export-use-babel nil)
          (org-html-htmlize-output-type nil))
      (delay-mode-hooks (org-mode))
      (org-export-as
       'html nil nil nil
       (list :language "it"
             :html-doctype "html5"
             :html-html5-fancy t
             :html-head intonaco-sito-head
             :html-head-include-default-style nil
             :html-head-include-scripts nil
             :html-preamble intonaco-sito-preamble
             :html-postamble nil
             :section-numbers nil
             :with-toc (if (intonaco-sito--index-p file) nil 2))))))

(defun intonaco-sito--linked (html)
  "HTML with the links to the README pointing to the index, which is where it is."
  (replace-regexp-in-string "href=\"README\\.html" "href=\"index.html" html t t))

(defun intonaco-sito-build ()
  "Write the site: a page for every chapter, the style and the logo."
  (make-directory intonaco-sito-dest t)
  (dolist (file (directory-files (expand-file-name "libro" intonaco-sito-root) t "\\.org\\'"))
    (let ((page (expand-file-name (intonaco-sito--page file) intonaco-sito-dest))
          (html (intonaco-sito--linked (intonaco-sito--html file))))
      (with-temp-file page (insert html))
      (message "%s" (file-name-nondirectory page))))
  (dolist (file '("site/style.css" "logo.svg"))
    (copy-file (expand-file-name file intonaco-sito-root)
               (expand-file-name (file-name-nondirectory file) intonaco-sito-dest)
               t)))

(provide 'sito)

;;; sito.el ends here
