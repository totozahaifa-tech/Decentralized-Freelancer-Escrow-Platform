(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-rating (err u203))
(define-constant err-already-rated (err u204))

(define-map user-reputation
  { user: principal }
  {
    total-score: uint,
    total-ratings: uint,
    completed-projects: uint,
    cancelled-projects: uint
  }
)

(define-map escrow-ratings
  { escrow-id: uint }
  {
    client-rated: bool,
    freelancer-rated: bool,
    client-rating: uint,
    freelancer-rating: uint
  }
)

(define-read-only (get-reputation (user principal))
  (default-to 
    { total-score: u0, total-ratings: u0, completed-projects: u0, cancelled-projects: u0 }
    (map-get? user-reputation { user: user })
  )
)

(define-read-only (get-average-rating (user principal))
  (let ((rep (get-reputation user)))
    (if (> (get total-ratings rep) u0)
      (/ (get total-score rep) (get total-ratings rep))
      u0
    )
  )
)

(define-read-only (get-completion-rate (user principal))
  (let ((rep (get-reputation user)))
    (let ((total (+ (get completed-projects rep) (get cancelled-projects rep))))
      (if (> total u0)
        (/ (* (get completed-projects rep) u100) total)
        u0
      )
    )
  )
)

(define-read-only (get-escrow-rating (escrow-id uint))
  (map-get? escrow-ratings { escrow-id: escrow-id })
)

(define-public (rate-user (escrow-id uint) (rated-user principal) (rating uint))
  (let (
    (existing-rating (default-to 
      { client-rated: false, freelancer-rated: false, client-rating: u0, freelancer-rating: u0 }
      (get-escrow-rating escrow-id)
    ))
    (user-rep (get-reputation rated-user))
  )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    (asserts! 
      (if (is-eq tx-sender rated-user)
        false
        (not (get client-rated existing-rating))
      )
      err-already-rated
    )
    (map-set escrow-ratings
      { escrow-id: escrow-id }
      (merge existing-rating { 
        client-rated: true, 
        client-rating: rating 
      })
    )
    (map-set user-reputation
      { user: rated-user }
      {
        total-score: (+ (get total-score user-rep) rating),
        total-ratings: (+ (get total-ratings user-rep) u1),
        completed-projects: (get completed-projects user-rep),
        cancelled-projects: (get cancelled-projects user-rep)
      }
    )
    (ok true)
  )
)

(define-public (record-project-completion (user principal))
  (let ((rep (get-reputation user)))
    (map-set user-reputation
      { user: user }
      (merge rep { completed-projects: (+ (get completed-projects rep) u1) })
    )
    (ok true)
  )
)

(define-public (record-project-cancellation (user principal))
  (let ((rep (get-reputation user)))
    (map-set user-reputation
      { user: user }
      (merge rep { cancelled-projects: (+ (get cancelled-projects rep) u1) })
    )
    (ok true)
  )
)
