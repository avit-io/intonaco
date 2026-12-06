;;; logo.el --- Intonaco's logo  -*- lexical-binding: t; -*-

;; The logo, stippled like bottega's and Scalpello's. A piece of wall on a floor in perspective:
;; on the left the bare bricks, on the right the intonaco, the fresh plaster, smooth and light,
;; spread up to the ragged edge where the day's work stops (the giornata, in a fresco). In front,
;; laid on the ground, the trowel that spread it. The intonaco is what the fresco is painted on.
;;
;;   emacs --batch -l tools/logo.el > logo.svg             the image, black on white
;;   emacs --batch -l tools/logo.el page > logo-page.svg   Ocra's ink, no background
;;   rsvg-convert logo.svg -o logo.png                     a raster preview
;;
;; Deterministic: the same seed, the same dots. The generator is Racket's (MRG32k3a), started where
;; Racket's (random-seed 1305) leaves it, as for the other two logos.

;;; Code:

;;;; The generator

(defun logo--generator (racket-state)
  "A generator from RACKET-STATE, the vector of `pseudo-random-generator->vector'."
  (let ((v racket-state))
    ;; Racket lists the newest first: x12 x11 x10 x22 x21 x20
    (vector (aref v 2) (aref v 1) (aref v 0) (aref v 5) (aref v 4) (aref v 3))))

(defun logo--random (s)
  "The next number of S in (0, 1), as Racket's (random) gives it."
  (let ((p1 (mod (- (* 1403580 (aref s 1)) (* 810728 (aref s 0))) 4294967087))
        (p2 (mod (- (* 527612 (aref s 5)) (* 1370589 (aref s 3))) 4294944443)))
    (aset s 0 (aref s 1)) (aset s 1 (aref s 2)) (aset s 2 p1)
    (aset s 3 (aref s 4)) (aset s 4 (aref s 5)) (aset s 5 p2)
    (* (float (1+ (if (> p1 p2) (- p1 p2) (+ (- p1 p2) 4294967087)))) (/ 1.0 4294967088))))

(defun logo--sqr (x) (* x x))

(defconst logo-side 400)

;; The vanishing point on the horizon: everything that recedes goes there.
(defconst logo-fx 300) (defconst logo-horizon 30)

;;;; The wall
;; The front face is a rectangle; the top face comes from pushing the upper edge towards the
;; vanishing point, the side face is the thickness of the wall, in shadow.

(defconst logo-left 46) (defconst logo-right 250) (defconst logo-top 118) (defconst logo-bottom 282)
(defconst logo-depth 0.16)                                  ; a wall: thinner than a block
(defun logo--towards-vanishing (x y tt)
  (cons (+ x (* (- logo-fx x) tt)) (+ y (* (- logo-horizon y) tt))))
(defconst logo-left-back (car (logo--towards-vanishing logo-left logo-top logo-depth)))
(defconst logo-top-back (cdr (logo--towards-vanishing logo-left logo-top logo-depth)))
(defconst logo-right-back (car (logo--towards-vanishing logo-right logo-top logo-depth)))

(defun logo--on-front-face (x y)
  (and (<= logo-left x logo-right) (<= logo-top y logo-bottom)))

(defun logo--on-side-face (x y)                 ; on the right, towards the vanishing point
  (and (<= logo-right x logo-right-back)
       (let* ((tt (/ (- x logo-right) (- logo-right-back logo-right)))
              (up (+ logo-top (* tt (- logo-top-back logo-top))))
              (down (+ logo-bottom
                       (* tt (- (+ logo-bottom (* (- logo-horizon logo-bottom) logo-depth)) logo-bottom)))))
         (<= up y down))))

(defun logo--on-top-face (x y)
  (and (<= logo-top-back y logo-top)
       (let* ((tt (/ (- logo-top y) (- logo-top logo-top-back)))
              (l (+ logo-left (* tt (- logo-left-back logo-left))))
              (r (+ logo-right (* tt (- logo-right-back logo-right)))))
         (<= l x r))))

;;;; The bricks and the plaster
;; Courses of bricks, every other one shifted by half a brick; the mortar between them is dark.
;; The plaster covers the wall from an edge that wanders, as a trowel leaves it.

(defconst logo-course 15) (defconst logo-brick 36)

(defun logo--bricks (x y)
  (let* ((row (floor (/ (- y logo-top) logo-course)))
         (shift (if (= 0 (logand row 1)) 0 (/ logo-brick 2)))
         (in-row (- (- y logo-top) (* row logo-course)))
         (in-brick (mod (+ (- x logo-left) shift) logo-brick)))
    (if (or (< in-row 3.4) (< in-brick 3.4))
        0.04                                          ; the mortar, pale between the bricks
      ;; each brick a little different, as fired bricks are
      (+ 0.66 (* 0.12 (sin (+ (* 1.7 row) (* 2.3 (floor (/ (+ (- x logo-left) shift) logo-brick))))))))))

(defun logo--edge (y)
  "Where the plaster begins, at height Y: the edge of the day's work."
  (+ 134 (* 11 (sin (/ y 17.0))) (* 4 (sin (/ y 5.3))) (* 2 (sin (/ y 2.1)))))

(defun logo--wall (x y)
  (let ((e (logo--edge y)))
    (cond ((< x (- e 4)) (logo--bricks x y))
          ((< x e) 0.95)                              ; the cut edge of the plaster, in its thickness
          ((< x (+ e 3)) 0.02)                        ; the edge catches the light
          (t 0.12))))                                 ; the plaster: smooth, barely veiled

;;;; The trowel, laid on the ground
;; Along the line from the end of the handle to the point: the handle, the neck, and the blade,
;; a leaf that widens and comes to a point, bright steel with a dark rim.

(defconst logo-heel '(62 . 352)) (defconst logo-point '(302 . 336))
(defconst logo-axis
  (let* ((ax (- (car logo-point) (car logo-heel))) (ay (- (cdr logo-point) (cdr logo-heel)))
         (n (sqrt (+ (logo--sqr ax) (logo--sqr ay)))))
    (list ax ay n)))

(defun logo--trowel (x y &optional offset-x offset-y)
  (let* ((ax (nth 0 logo-axis)) (ay (nth 1 logo-axis)) (n (nth 2 logo-axis))
         (px (- x (car logo-heel) (or offset-x 0))) (py (- y (cdr logo-heel) (or offset-y 0)))
         (u (/ (+ (* px ax) (* py ay)) n))                    ; along the axis
         (v (/ (- (* py ax) (* px ay)) n))                    ; across it
         (blade (* 0.5 n))                                    ; where the blade begins
         (half
          (cond ((< u 0) nil)
                ((< u (* 0.3 n)) (+ 4.5 (* 1.5 (sin (* float-pi (/ u (* 0.3 n)))))))   ; the handle
                ((< u blade) 1.8)                                                   ; the neck
                ((< u n) (let ((tt (/ (- u blade) (- n blade))))       ; the blade: wide at once,
                           (* 21 (min 1 (* 7 tt)) (expt (- 1 tt) 0.85))))     ; then to the point
                (t nil))))
    (and half (< (abs v) half)
         (cond ((< u (* 0.3 n)) (if (< v -2) 0.5 0.95))      ; the wooden handle, a line of light
               ((< u blade) 0.95)                             ; the neck, dark iron
               ((> (abs v) (- half 2.2)) 0.9)                 ; the rim of the blade
               ((< v -5) 0.1)                                 ; the blade catches the light
               (t 0.34)))))

;;;; The floor
;; Square tiles in central perspective, as in bottega and Scalpello; far away they fade.

(defconst logo-eye 60) (defconst logo-tile 24) (defconst logo-half-width 4)

(defun logo--floor-tiles (x y)
  (if (<= y logo-horizon)
      0
    (let* ((distance (/ (* logo-eye 400) (- y logo-horizon)))
           (sideways (/ (* (- x logo-fx) distance) 400))
           (dark (= 1 (logand 1 (+ (floor (/ sideways logo-tile)) (floor (/ distance logo-tile))))))
           (fade (max 0 (min 1 (/ (- y 225) 80)))))
      (if (< (abs sideways) (* logo-half-width logo-tile))
          (* fade (if dark 0.5 0.02))
        0))))

(defun logo--wall-shadow (x y)
  (let* ((ex (/ (- x (+ logo-right 40)) 66)) (ey (/ (- y (- logo-bottom 6)) 14))
         (s (+ (logo--sqr ex) (logo--sqr ey))))
    (if (< s 1) (* 0.9 (expt (- 1 s) 0.5)) 0)))

;;;; The scene: what stands in front covers what stands behind

(defun logo--darkness (x y)
  (cond
   ((logo--trowel x y))
   ((logo--trowel x y -3 5) (max 0.55 (logo--floor-tiles x y)))   ; the shadow of the trowel
   ((logo--on-front-face x y) (logo--wall x y))
   ((logo--on-top-face x y) 0.11)
   ((logo--on-side-face x y) 0.62)
   (t (max (logo--wall-shadow x y) (logo--floor-tiles x y)))))

;;;; The dots
;; Candidates in random order, kept with probability equal to the darkness, never too close.

(defun logo--stipple (n)
  (let* ((random (logo--generator   ; Giotto paints the Scrovegni chapel: (random-seed 1305)
                  [1148000779 2656724382 1220390026 2932029104 3740521908 3433698642]))
         (cell 11)
         (cells (/ logo-side cell))
         (grid (make-vector (* (1+ cells) (1+ cells)) nil))
         (at (lambda (i j) (and (<= 0 i cells) (<= 0 j cells) (+ (* i (1+ cells)) j))))
         (dots '()))
    (dotimes (_ n)
      (let* ((x (* logo-side (logo--random random))) (y (* logo-side (logo--random random)))
             (d (logo--darkness x y))
             (i (/ (floor x) cell)) (j (/ (floor y) cell)))
        (when (and (< (logo--random random) (expt d 0.8))
                   ;; darker, closer: from 1.8 to 10.8
                   (let ((distance (+ 1.8 (* 9 (expt (- 1 d) 1.5)))) (near nil))
                     (dolist (di '(-1 0 1))
                       (dolist (dj '(-1 0 1))
                         (let ((k (funcall at (+ i di) (+ j dj))))
                           (when k
                             (dolist (p (aref grid k))
                               (when (< (+ (logo--sqr (- x (car p))) (logo--sqr (- y (cdr p))))
                                        (logo--sqr distance))
                                 (setq near t)))))))
                     (not near)))
          (let ((k (funcall at i j)))
            (aset grid k (cons (cons x y) (aref grid k))))
          (push (cons x y) dots))))
    (nreverse dots)))

(defun logo--tenth (x)
  "X to a tenth, printed as Racket prints it."
  (format "%s" (/ (fround (* 10 x)) 10)))

(defun logo-svg (dots &optional background ink)
  "DOTS as an SVG: on BACKGROUND (nil for none), in INK."
  (with-output-to-string
    (princ (format "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 %d %d\" width=\"%d\" height=\"%d\">\n"
                   logo-side logo-side logo-side logo-side))
    (when background
      (princ (format "<rect width=\"100%%\" height=\"100%%\" fill=\"%s\"/>\n" background)))
    (princ (format "<g fill=\"%s\">\n" ink))
    (dolist (p dots)
      (princ (format "<circle cx=\"%s\" cy=\"%s\" r=\"1.3\"/>\n" (logo--tenth (car p)) (logo--tenth (cdr p)))))
    (princ "</g>\n</svg>\n")))

(when noninteractive
  (mapc #'byte-compile '(logo--random logo--sqr logo--on-front-face logo--on-side-face logo--on-top-face
                         logo--bricks logo--edge logo--wall logo--trowel logo--floor-tiles logo--wall-shadow
                         logo--darkness logo--stipple))
  (let ((dots (logo--stipple 400000)))
    (princ (if (equal command-line-args-left '("page"))
               (logo-svg dots nil "#15130f")   ; the ink of light Ocra
             (logo-svg dots "#fff" "#111"))))
  (setq command-line-args-left nil))

;;; logo.el ends here
