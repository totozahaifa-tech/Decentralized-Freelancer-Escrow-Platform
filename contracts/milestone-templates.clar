(define-constant err-not-found (err u401))
(define-constant err-unauthorized (err u402))
(define-constant err-invalid-params (err u403))
(define-constant err-template-full (err u404))

(define-data-var next-template-id uint u1)

(define-map templates
  { template-id: uint }
  {
    creator: principal,
    name: (string-ascii 50),
    total-milestones: uint
  }
)

(define-map template-milestones
  { template-id: uint, index: uint }
  {
    description: (string-ascii 200),
    amount: uint
  }
)

(define-read-only (get-template (template-id uint))
  (map-get? templates { template-id: template-id })
)

(define-read-only (get-template-milestone (template-id uint) (index uint))
  (map-get? template-milestones { template-id: template-id, index: index })
)

(define-public (create-template (name (string-ascii 50)))
  (let ((template-id (var-get next-template-id)))
    (asserts! (> (len name) u0) err-invalid-params)
    (map-set templates
      { template-id: template-id }
      {
        creator: tx-sender,
        name: name,
        total-milestones: u0
      }
    )
    (var-set next-template-id (+ template-id u1))
    (ok template-id)
  )
)

(define-public (add-template-milestone (template-id uint) (description (string-ascii 200)) (amount uint))
  (let (
    (template (unwrap! (get-template template-id) err-not-found))
    (milestone-count (get total-milestones template))
  )
    (asserts! (is-eq tx-sender (get creator template)) err-unauthorized)
    (asserts! (< milestone-count u10) err-template-full)
    (asserts! (> amount u0) err-invalid-params)
    (asserts! (> (len description) u0) err-invalid-params)
    (map-set template-milestones
      { template-id: template-id, index: (+ milestone-count u1) }
      { description: description, amount: amount }
    )
    (map-set templates
      { template-id: template-id }
      (merge template { total-milestones: (+ milestone-count u1) })
    )
    (ok (+ milestone-count u1))
  )
)
