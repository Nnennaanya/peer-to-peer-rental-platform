;; rental-dispute-resolution
;; Smart contract to handle disputes between renters and owners

;; Constants
(define-constant CONTRACT-ADMIN tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u2001))
(define-constant ERR-DISPUTE-NOT-FOUND (err u2002))
(define-constant ERR-DISPUTE-ALREADY-EXISTS (err u2003))
(define-constant ERR-INVALID-STATUS (err u2004))
(define-constant ERR-INVALID-RATING (err u2005))
(define-constant ERR-INVALID-LENGTH (err u2006))

(define-constant STATUS-OPEN u0)
(define-constant STATUS-UNDER-REVIEW u1)
(define-constant STATUS-RESOLVED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-APPEALED u4)

;; Data Variables
(define-data-var dispute-id-counter uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map disputes
  { dispute-id: uint }
  {
    rental-id: uint,
    owner: principal,
    renter: principal,
    claimant: principal,
    status: uint,
    opened-at: uint,
    resolved-at: (optional uint),
    decision: (optional (string-ascii 200))
  }
)

(define-map dispute-evidence
  { dispute-id: uint, submitter: principal, index: uint }
  { content: (string-ascii 500), submitted-at: uint }
)

(define-map dispute-scores
  { dispute-id: uint }
  { owner-score: uint, renter-score: uint }
)

;; Public functions

(define-public (submit-dispute (rental-id uint) (owner principal) (renter principal) (details (string-ascii 200)))
  (let
    (
      (new-id (+ (var-get dispute-id-counter) u1))
      (now u1000)
    )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len details) u0) ERR-INVALID-LENGTH)
    (map-set disputes { dispute-id: new-id }
      {
        rental-id: rental-id,
        owner: owner,
        renter: renter,
        claimant: tx-sender,
        status: STATUS-OPEN,
        opened-at: now,
        resolved-at: none,
        decision: none
      }
    )
    (map-set dispute-evidence { dispute-id: new-id, submitter: tx-sender, index: u0 }
      { content: details, submitted-at: now })
    (var-set dispute-id-counter new-id)
    (ok new-id)
  )
)

(define-public (provide-evidence (dispute-id uint) (content (string-ascii 500)))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
      (now u1000)
      (next-index (get-next-evidence-index dispute-id))
      (is-party (or (is-eq tx-sender (get owner dispute)) (is-eq tx-sender (get renter dispute)) (is-eq tx-sender (get claimant dispute))))
    )
    (asserts! is-party ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status dispute) STATUS-OPEN) ERR-INVALID-STATUS)
    (asserts! (> (len content) u0) ERR-INVALID-LENGTH)
    (map-set dispute-evidence { dispute-id: dispute-id, submitter: tx-sender, index: next-index }
      { content: content, submitted-at: now })
    (ok true)
  )
)

(define-public (move-to-review (dispute-id uint))
  (let ((dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status dispute) STATUS-OPEN) ERR-INVALID-STATUS)
    (map-set disputes { dispute-id: dispute-id } (merge dispute { status: STATUS-UNDER-REVIEW }))
    (ok true)
  )
)

(define-public (resolve-dispute (dispute-id uint) (owner-score uint) (renter-score uint) (decision (string-ascii 200)))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
      (now u1000)
    )
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status dispute) STATUS-UNDER-REVIEW) ERR-INVALID-STATUS)
    (map-set dispute-scores { dispute-id: dispute-id } { owner-score: owner-score, renter-score: renter-score })
    (map-set disputes { dispute-id: dispute-id } (merge dispute { status: STATUS-RESOLVED, resolved-at: (some now), decision: (some decision) }))
    (ok true)
  )
)

(define-public (appeal (dispute-id uint) (reason (string-ascii 200)))
  (let ((dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND)))
    (asserts! (or (is-eq tx-sender (get owner dispute)) (is-eq tx-sender (get renter dispute))) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status dispute) STATUS-RESOLVED) ERR-INVALID-STATUS)
    (map-set disputes { dispute-id: dispute-id } (merge dispute { status: STATUS-APPEALED }))
    reason ;; unused parameter
    (ok true)
  )
)

(define-public (close-dispute (dispute-id uint))
  (let ((dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq (get status dispute) STATUS-RESOLVED) (is-eq (get status dispute) STATUS-REJECTED)) ERR-INVALID-STATUS)
    (map-set disputes { dispute-id: dispute-id } (merge dispute { status: STATUS-RESOLVED }))
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-ADMIN) ERR-NOT-AUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-only functions
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-scores (dispute-id uint))
  (map-get? dispute-scores { dispute-id: dispute-id })
)

(define-read-only (is-paused)
  (var-get contract-paused)
)

;; Private helpers
(define-private (get-next-evidence-index (dispute-id uint))
  ;; Simple counter for evidence index
  (+ dispute-id u1)
)
