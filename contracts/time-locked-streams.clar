(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-params (err u303))
(define-constant err-already-claimed (err u304))
(define-constant err-not-claimable (err u305))
(define-constant err-stream-active (err u306))

(define-data-var next-stream-id uint u1)

(define-map payment-streams
  { stream-id: uint }
  {
    payer: principal,
    recipient: principal,
    total-amount: uint,
    amount-per-interval: uint,
    interval-blocks: uint,
    start-block: uint,
    total-intervals: uint,
    claimed-intervals: uint,
    status: (string-ascii 10)
  }
)

(define-read-only (get-stream (stream-id uint))
  (map-get? payment-streams { stream-id: stream-id })
)

(define-read-only (calculate-claimable (stream-id uint))
  (match (get-stream stream-id)
    stream
      (let (
        (elapsed-blocks (- stacks-block-height (get start-block stream)))
        (elapsed-intervals (/ elapsed-blocks (get interval-blocks stream)))
        (max-intervals (get total-intervals stream))
        (claimed (get claimed-intervals stream))
        (available-intervals (if (> elapsed-intervals max-intervals) 
          max-intervals 
          elapsed-intervals))
        (claimable-intervals (if (> available-intervals claimed) 
          (- available-intervals claimed) 
          u0))
      )
        (ok (* claimable-intervals (get amount-per-interval stream)))
      )
    err-not-found
  )
)

(define-public (create-stream 
  (recipient principal) 
  (amount-per-interval uint) 
  (interval-blocks uint) 
  (total-intervals uint))
  (let (
    (stream-id (var-get next-stream-id))
    (total-amount (* amount-per-interval total-intervals))
  )
    (asserts! (> amount-per-interval u0) err-invalid-params)
    (asserts! (> interval-blocks u0) err-invalid-params)
    (asserts! (> total-intervals u0) err-invalid-params)
    (asserts! (not (is-eq tx-sender recipient)) err-unauthorized)
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    (map-set payment-streams
      { stream-id: stream-id }
      {
        payer: tx-sender,
        recipient: recipient,
        total-amount: total-amount,
        amount-per-interval: amount-per-interval,
        interval-blocks: interval-blocks,
        start-block: stacks-block-height,
        total-intervals: total-intervals,
        claimed-intervals: u0,
        status: "active"
      }
    )
    (var-set next-stream-id (+ stream-id u1))
    (ok stream-id)
  )
)

(define-public (claim-payment (stream-id uint))
  (let (
    (stream (unwrap! (get-stream stream-id) err-not-found))
    (claimable-amount (unwrap! (calculate-claimable stream-id) err-not-found))
    (elapsed-blocks (- stacks-block-height (get start-block stream)))
    (elapsed-intervals (/ elapsed-blocks (get interval-blocks stream)))
    (available-intervals (if (> elapsed-intervals (get total-intervals stream))
      (get total-intervals stream)
      elapsed-intervals))
  )
    (asserts! (is-eq tx-sender (get recipient stream)) err-unauthorized)
    (asserts! (is-eq (get status stream) "active") err-not-claimable)
    (asserts! (> claimable-amount u0) err-already-claimed)
    (try! (as-contract (stx-transfer? claimable-amount tx-sender (get recipient stream))))
    (let ((is-complete (is-eq available-intervals (get total-intervals stream))))
      (map-set payment-streams
        { stream-id: stream-id }
        (merge stream { 
          claimed-intervals: available-intervals,
          status: (if is-complete "completed" "active")
        })
      )
      (ok claimable-amount)
    )
  )
)

(define-public (cancel-stream (stream-id uint))
  (let (
    (stream (unwrap! (get-stream stream-id) err-not-found))
    (claimable (unwrap! (calculate-claimable stream-id) err-not-found))
    (claimed-amount (* (get claimed-intervals stream) (get amount-per-interval stream)))
    (refund-amount (- (get total-amount stream) claimed-amount claimable))
  )
    (asserts! (is-eq tx-sender (get payer stream)) err-unauthorized)
    (asserts! (is-eq (get status stream) "active") err-stream-active)
    (if (> claimable u0)
      (try! (as-contract (stx-transfer? claimable tx-sender (get recipient stream))))
      true
    )
    (if (> refund-amount u0)
      (try! (as-contract (stx-transfer? refund-amount tx-sender (get payer stream))))
      true
    )
    (map-set payment-streams
      { stream-id: stream-id }
      (merge stream { status: "cancelled" })
    )
    (ok true)
  )
)