(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-milestone-not-ready (err u107))

(define-data-var next-escrow-id uint u1)

(define-map escrows
  { escrow-id: uint }
  {
    client: principal,
    freelancer: principal,
    amount: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint)
  }
)

(define-map milestones
  { escrow-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    amount: uint,
    status: (string-ascii 20),
    approved-at: (optional uint)
  }
)

(define-map escrow-milestone-count
  { escrow-id: uint }
  { count: uint }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows { escrow-id: escrow-id })
)

(define-read-only (get-milestone (escrow-id uint) (milestone-id uint))
  (map-get? milestones { escrow-id: escrow-id, milestone-id: milestone-id })
)

(define-read-only (get-user-balance (user principal))
  (default-to { balance: u0 } (map-get? user-balances { user: user }))
)

(define-read-only (get-milestone-count (escrow-id uint))
  (default-to { count: u0 } (map-get? escrow-milestone-count { escrow-id: escrow-id }))
)

(define-private (update-balance (user principal) (amount uint) (add bool))
  (let ((current-balance (get balance (get-user-balance user))))
    (if add
      (map-set user-balances { user: user } { balance: (+ current-balance amount) })
      (if (>= current-balance amount)
        (map-set user-balances { user: user } { balance: (- current-balance amount) })
        false
      )
    )
  )
)

(define-public (create-escrow (freelancer principal) (amount uint))
  (let (
    (escrow-id (var-get next-escrow-id))
    (current-block stacks-block-height)
  )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (is-eq tx-sender freelancer)) err-unauthorized)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set escrows
      { escrow-id: escrow-id }
      {
        client: tx-sender,
        freelancer: freelancer,
        amount: amount,
        status: "active",
        created-at: current-block,
        completed-at: none
      }
    )
    (var-set next-escrow-id (+ escrow-id u1))
    (ok escrow-id)
  )
)

(define-public (add-milestone (escrow-id uint) (description (string-ascii 200)) (amount uint))
  (let (
    (escrow (unwrap! (get-escrow escrow-id) err-not-found))
    (milestone-count (get count (get-milestone-count escrow-id)))
    (new-milestone-id (+ milestone-count u1))
  )
    (asserts! (is-eq tx-sender (get client escrow)) err-unauthorized)
    (asserts! (is-eq (get status escrow) "active") err-invalid-status)
    (asserts! (> amount u0) err-invalid-amount)
    (map-set milestones
      { escrow-id: escrow-id, milestone-id: new-milestone-id }
      {
        description: description,
        amount: amount,
        status: "pending",
        approved-at: none
      }
    )
    (map-set escrow-milestone-count
      { escrow-id: escrow-id }
      { count: new-milestone-id }
    )
    (ok new-milestone-id)
  )
)

(define-public (submit-milestone (escrow-id uint) (milestone-id uint))
  (let (
    (escrow (unwrap! (get-escrow escrow-id) err-not-found))
    (milestone (unwrap! (get-milestone escrow-id milestone-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get freelancer escrow)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "pending") err-invalid-status)
    (map-set milestones
      { escrow-id: escrow-id, milestone-id: milestone-id }
      (merge milestone { status: "submitted" })
    )
    (ok true)
  )
)

(define-public (approve-milestone (escrow-id uint) (milestone-id uint))
  (let (
    (escrow (unwrap! (get-escrow escrow-id) err-not-found))
    (milestone (unwrap! (get-milestone escrow-id milestone-id) err-not-found))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender (get client escrow)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "submitted") err-invalid-status)
    (map-set milestones
      { escrow-id: escrow-id, milestone-id: milestone-id }
      (merge milestone { 
        status: "approved", 
        approved-at: (some current-block) 
      })
    )
    (update-balance (get freelancer escrow) (get amount milestone) true)
    (ok true)
  )
)

(define-public (withdraw-funds)
  (let ((balance (get balance (get-user-balance tx-sender))))
    (asserts! (> balance u0) err-insufficient-funds)
    (try! (as-contract (stx-transfer? balance tx-sender tx-sender)))
    (map-set user-balances { user: tx-sender } { balance: u0 })
    (ok balance)
  )
)

(define-public (complete-escrow (escrow-id uint))
  (let (
    (escrow (unwrap! (get-escrow escrow-id) err-not-found))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender (get client escrow)) err-unauthorized)
    (asserts! (is-eq (get status escrow) "active") err-invalid-status)
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow { 
        status: "completed", 
        completed-at: (some current-block) 
      })
    )
    (ok true)
  )
)

(define-public (cancel-escrow (escrow-id uint))
  (let (
    (escrow (unwrap! (get-escrow escrow-id) err-not-found))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender (get client escrow)) err-unauthorized)
    (asserts! (is-eq (get status escrow) "active") err-invalid-status)
    (asserts! (< (+ (get created-at escrow) u144) current-block) err-milestone-not-ready)
    (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get client escrow))))
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow { 
        status: "cancelled", 
        completed-at: (some current-block) 
      })
    )
    (ok true)
  )
)

(define-public (dispute-milestone (escrow-id uint) (milestone-id uint))
  (let (
    (escrow (unwrap! (get-escrow escrow-id) err-not-found))
    (milestone (unwrap! (get-milestone escrow-id milestone-id) err-not-found))
  )
    (asserts! (or (is-eq tx-sender (get client escrow)) (is-eq tx-sender (get freelancer escrow))) err-unauthorized)
    (asserts! (is-eq (get status milestone) "submitted") err-invalid-status)
    (map-set milestones
      { escrow-id: escrow-id, milestone-id: milestone-id }
      (merge milestone { status: "disputed" })
    )
    (ok true)
  )
)

(define-public (resolve-dispute (escrow-id uint) (milestone-id uint) (approve bool))
  (let (
    (escrow (unwrap! (get-escrow escrow-id) err-not-found))
    (milestone (unwrap! (get-milestone escrow-id milestone-id) err-not-found))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status milestone) "disputed") err-invalid-status)
    (if approve
      (begin
        (map-set milestones
          { escrow-id: escrow-id, milestone-id: milestone-id }
          (merge milestone { 
            status: "approved", 
            approved-at: (some current-block) 
          })
        )
        (update-balance (get freelancer escrow) (get amount milestone) true)
      )
      (map-set milestones
        { escrow-id: escrow-id, milestone-id: milestone-id }
        (merge milestone { status: "rejected" })
      )
    )
    (ok approve)
  )
)

(define-read-only (get-escrow-details (escrow-id uint))
  (match (get-escrow escrow-id)
    escrow-data (ok escrow-data)
    err-not-found
  )
)

(define-read-only (get-milestone-details (escrow-id uint) (milestone-id uint))
  (match (get-milestone escrow-id milestone-id)
    milestone-data (ok milestone-data)
    err-not-found
  )
)
