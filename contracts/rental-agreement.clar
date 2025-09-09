;; rental-agreement
;; Smart contract to manage rental terms, deposits, and timelines

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-RENTAL-NOT-FOUND (err u1002))
(define-constant ERR-RENTAL-ALREADY-EXISTS (err u1003))
(define-constant ERR-INVALID-AMOUNT (err u1004))
(define-constant ERR-RENTAL-EXPIRED (err u1005))
(define-constant ERR-RENTAL-ACTIVE (err u1006))
(define-constant ERR-INSUFFICIENT-DEPOSIT (err u1007))
(define-constant ERR-INVALID-STATUS (err u1008))
(define-constant ERR-ALREADY-CONFIRMED (err u1009))
(define-constant ERR-NOT-CONFIRMED (err u1010))

;; Rental status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-CONFIRMED u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-CANCELLED u4)
(define-constant STATUS-DISPUTED u5)

;; Data Variables
(define-data-var rental-id-counter uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map rentals
  { rental-id: uint }
  {
    owner: principal,
    renter: principal,
    item-name: (string-ascii 100),
    daily-rate: uint,
    deposit-amount: uint,
    start-date: uint,
    end-date: uint,
    status: uint,
    owner-confirmed: bool,
    renter-confirmed: bool,
    created-at: uint,
    completed-at: (optional uint)
  }
)

(define-map rental-deposits
  { rental-id: uint }
  {
    owner-deposit: uint,
    renter-deposit: uint,
    total-payment: uint
  }
)

(define-map user-rentals
  { user: principal }
  { rental-count: uint, active-rentals: (list 50 uint) }
)

(define-map rental-ratings
  { rental-id: uint }
  {
    owner-rating: (optional uint),
    renter-rating: (optional uint),
    owner-feedback: (optional (string-ascii 500)),
    renter-feedback: (optional (string-ascii 500))
  }
)

;; Public Functions

;; Create a new rental agreement
(define-public (create-rental
    (renter principal)
    (item-name (string-ascii 100))
    (daily-rate uint)
    (deposit-amount uint)
    (start-date uint)
    (end-date uint)
  )
  (let
    (
      (new-id (+ (var-get rental-id-counter) u1))
      (current-time u1000)
    )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (> daily-rate u0) ERR-INVALID-AMOUNT)
    (asserts! (> deposit-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> end-date start-date) ERR-INVALID-AMOUNT)
    (asserts! (> start-date current-time) ERR-INVALID-AMOUNT)
    (asserts! (not (is-eq tx-sender renter)) ERR-NOT-AUTHORIZED)
    
    (map-set rentals
      { rental-id: new-id }
      {
        owner: tx-sender,
        renter: renter,
        item-name: item-name,
        daily-rate: daily-rate,
        deposit-amount: deposit-amount,
        start-date: start-date,
        end-date: end-date,
        status: STATUS-PENDING,
        owner-confirmed: true,
        renter-confirmed: false,
        created-at: current-time,
        completed-at: none
      }
    )
    
    (map-set rental-deposits
      { rental-id: new-id }
      {
        owner-deposit: u0,
        renter-deposit: u0,
        total-payment: u0
      }
    )
    
    (var-set rental-id-counter new-id)
    (update-user-rental-count tx-sender new-id)
    (ok new-id)
  )
)

;; Confirm rental agreement (renter confirms)
(define-public (confirm-rental (rental-id uint))
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get renter rental)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status rental) STATUS-PENDING) ERR-INVALID-STATUS)
    (asserts! (not (get renter-confirmed rental)) ERR-ALREADY-CONFIRMED)
    
    (map-set rentals
      { rental-id: rental-id }
      (merge rental { renter-confirmed: true, status: STATUS-CONFIRMED })
    )
    
    (update-user-rental-count tx-sender rental-id)
    (ok true)
  )
)

;; Pay deposit and start rental
(define-public (pay-deposit (rental-id uint))
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
      (deposits (unwrap! (map-get? rental-deposits { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
      (deposit-amount (get deposit-amount rental))
      (rental-days (/ (- (get end-date rental) (get start-date rental)) u86400))
      (total-payment (+ deposit-amount (* (get daily-rate rental) rental-days)))
    )
    (asserts! (is-eq tx-sender (get renter rental)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status rental) STATUS-CONFIRMED) ERR-INVALID-STATUS)
    
    ;; Transfer payment from renter
    (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
    
    (map-set rental-deposits
      { rental-id: rental-id }
      (merge deposits {
        renter-deposit: deposit-amount,
        total-payment: total-payment
      })
    )
    
    (map-set rentals
      { rental-id: rental-id }
      (merge rental { status: STATUS-ACTIVE })
    )
    
    (ok true)
  )
)

;; Complete rental and release deposits
(define-public (complete-rental (rental-id uint))
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
      (deposits (unwrap! (map-get? rental-deposits { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
      (current-time u1000)
      (is-owner (is-eq tx-sender (get owner rental)))
      (is-renter (is-eq tx-sender (get renter rental)))
    )
    (asserts! (or is-owner is-renter) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status rental) STATUS-ACTIVE) ERR-INVALID-STATUS)
    (asserts! (>= current-time (get end-date rental)) ERR-INVALID-STATUS)
    
    ;; Release deposit back to renter
    (try! (as-contract (stx-transfer? (get renter-deposit deposits) tx-sender (get renter rental))))
    ;; Transfer payment to owner
    (try! (as-contract (stx-transfer? (- (get total-payment deposits) (get renter-deposit deposits)) 
                                     tx-sender (get owner rental))))
    
    (map-set rentals
      { rental-id: rental-id }
      (merge rental {
        status: STATUS-COMPLETED,
        completed-at: (some current-time)
      })
    )
    
    (ok true)
  )
)

;; Cancel rental agreement
(define-public (cancel-rental (rental-id uint))
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
      (deposits (unwrap! (map-get? rental-deposits { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
      (is-owner (is-eq tx-sender (get owner rental)))
      (is-renter (is-eq tx-sender (get renter rental)))
    )
    (asserts! (or is-owner is-renter) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq (get status rental) STATUS-PENDING)
                  (is-eq (get status rental) STATUS-CONFIRMED)) ERR-INVALID-STATUS)
    
    ;; Refund any deposits if paid
    (if (> (get renter-deposit deposits) u0)
      (try! (as-contract (stx-transfer? (get total-payment deposits) tx-sender (get renter rental))))
      true
    )
    
    (map-set rentals
      { rental-id: rental-id }
      (merge rental { status: STATUS-CANCELLED })
    )
    
    (ok true)
  )
)

;; Rate rental experience
(define-public (rate-rental
    (rental-id uint)
    (rating uint)
    (feedback (string-ascii 500))
  )
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) ERR-RENTAL-NOT-FOUND))
      (existing-rating (default-to 
        { owner-rating: none, renter-rating: none, owner-feedback: none, renter-feedback: none }
        (map-get? rental-ratings { rental-id: rental-id })
      ))
      (is-owner (is-eq tx-sender (get owner rental)))
      (is-renter (is-eq tx-sender (get renter rental)))
    )
    (asserts! (or is-owner is-renter) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status rental) STATUS-COMPLETED) ERR-INVALID-STATUS)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-AMOUNT)
    
    (if is-owner
      (map-set rental-ratings
        { rental-id: rental-id }
        (merge existing-rating {
          owner-rating: (some rating),
          owner-feedback: (some feedback)
        })
      )
      (map-set rental-ratings
        { rental-id: rental-id }
        (merge existing-rating {
          renter-rating: (some rating),
          renter-feedback: (some feedback)
        })
      )
    )
    
    (ok true)
  )
)

;; Emergency pause contract (admin only)
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-only functions

;; Get rental details
(define-read-only (get-rental (rental-id uint))
  (map-get? rentals { rental-id: rental-id })
)

;; Get rental deposits
(define-read-only (get-rental-deposits (rental-id uint))
  (map-get? rental-deposits { rental-id: rental-id })
)

;; Get user rental count
(define-read-only (get-user-rental-count (user principal))
  (default-to { rental-count: u0, active-rentals: (list) }
              (map-get? user-rentals { user: user }))
)

;; Get rental rating
(define-read-only (get-rental-rating (rental-id uint))
  (map-get? rental-ratings { rental-id: rental-id })
)

;; Get current rental counter
(define-read-only (get-rental-counter)
  (var-get rental-id-counter)
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Check if rental is expired
(define-read-only (is-rental-expired (rental-id uint))
  (match (map-get? rentals { rental-id: rental-id })
    rental
      (let ((current-time u1000))
        (> current-time (get end-date rental)))
    false
  )
)

;; Private functions

;; Update user rental count
(define-private (update-user-rental-count (user principal) (rental-id uint))
  (let
    (
      (current-data (default-to 
        { rental-count: u0, active-rentals: (list) }
        (map-get? user-rentals { user: user })
      ))
      (new-count (+ (get rental-count current-data) u1))
      (updated-list (unwrap-panic (as-max-len? 
                     (append (get active-rentals current-data) rental-id) u50)))
    )
    (map-set user-rentals
      { user: user }
      {
        rental-count: new-count,
        active-rentals: updated-list
      }
    )
  )
)
