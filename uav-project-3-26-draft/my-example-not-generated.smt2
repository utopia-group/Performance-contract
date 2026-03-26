(set-logic ALL)

; ----------------------------
; Action type
; ----------------------------
(declare-datatypes () ((Action Up Hold Down)))

; ----------------------------
; Parameters
; ----------------------------
(declare-const L Real)
(declare-const U Real)
(declare-const T Real)
(declare-const u Real)
(declare-const delta Real)
(declare-const epsilon Real)
(declare-const m Real)

; Example parameter assumptions
(assert (< L U))
(assert (< 0 u))
(assert (<= 0 delta))
(assert (<= 0 epsilon))
(assert (<= L T))
(assert (<= T U))
(assert (<= 0 m))

; Optional: plug in concrete values for a first run
(assert (= L 450.0))
(assert (= U 550.0))
(assert (= T 500.0))
(assert (= u 10.0))
(assert (= delta 2.0))
(assert (= epsilon 3.0))
(assert (= m 20.0))

; ----------------------------
; State variables
; current state: alt, altObs
; next state:    alt_next, altObs_next
; ----------------------------
(declare-const alt Real)
(declare-const altObs Real)
(declare-const alt_next Real)
(declare-const altObs_next Real)

; disturbance chosen by environment
(declare-const d Real)

; controller action
(declare-const a Action)

; ----------------------------
; Init, Safety, Invariant
; ----------------------------

; Initial states:
; true altitude starts safe, and observed altitude is within epsilon
(define-fun Init ((x Real) (y Real)) Bool
  (and (<= L x)
       (<= x U)
       (<= (- x epsilon) y)
       (<= y (+ x epsilon))))

; Safety only depends on true altitude
(define-fun Safe ((x Real)) Bool
  (and (<= L x) (<= x U)))

; A first candidate invariant:
;   1) true altitude safe
;   2) observation stays within epsilon of truth
(define-fun Inv ((x Real) (y Real)) Bool
  (and (Safe x)
       (<= (- x epsilon) y)
       (<= y (+ x epsilon))))

; ----------------------------
; Strategy
; ----------------------------
; Threshold strategy using observed altitude only:
;   if altObs >= T + m  => Down
;   if altObs <= T - m  => Up
;   otherwise           => Hold
;
; This is a direct encoding of your "margin" idea.
(define-fun Strategy ((y Real) (act Action)) Bool
  (ite (>= y (+ T m))
      (= act Down)
      (ite (<= y (- T m))
          (= act Up)
          (= act Hold))))

; ----------------------------
; Action effect
; ----------------------------
(define-fun Delta ((act Action)) Real
  (ite (= act Up) u
  (ite (= act Hold) 0.0
       (- u))))

; ----------------------------
; Transition
; ----------------------------
; 1) env picks d in [-delta, delta]
; 2) alt_next = alt + Delta(a) + d
; 3) altObs_next within epsilon of alt_next
(define-fun Trans ((x Real) (y Real) (act Action) (x2 Real) (y2 Real) (dist Real)) Bool
  (and (<= (- delta) dist)
       (<= dist delta)
       (= x2 (+ x (Delta act) dist))
       (<= (- x2 epsilon) y2)
       (<= y2 (+ x2 epsilon))))

; ----------------------------
; Verification condition:
; negate conjunction of:
;   1) init => inv
;   2) inv & strategy & trans => inv'
;   3) inv => safe
; ----------------------------
(assert
  (not
    (and
      ; initiation
      (forall ((x Real) (y Real))
        (=> (Init x y)
            (Inv x y)))

      ; consecution / inductiveness
      (forall ((x Real) (y Real) (act Action) (x2 Real) (y2 Real) (dist Real))
        (=> (and (Inv x y)
                 (Strategy y act)
                 (Trans x y act x2 y2 dist))
            (Inv x2 y2)))

      ; safety
      (forall ((x Real) (y Real))
        (=> (Inv x y)
            (Safe x)))
    )))

(check-sat)
(get-model)