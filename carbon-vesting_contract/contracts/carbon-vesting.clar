;; title: carbon-vesting
;; version: 1.0.0
;; summary: A smart contract managing time-locked carbon credit vesting schedules for project developers
;; description: This contract allows creating vesting schedules for carbon credits,
;;              enabling project developers to receive credits over time with cliff periods
;;              and linear vesting mechanisms.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-no-credits-available (err u105))
(define-constant err-vesting-not-started (err u106))
(define-constant err-already-revoked (err u107))

;; data vars
(define-data-var next-vesting-id uint u0)

;; data maps
;; Main vesting schedule storage
(define-map vesting-schedules
  { vesting-id: uint }
  {
    beneficiary: principal,
    start-block: uint,
    cliff-blocks: uint,
    duration-blocks: uint,
    total-amount: uint,
    released-amount: uint,
    revoked: bool,
    revocable: bool,
    creator: principal
  }
)

;; Track vesting IDs per beneficiary for easy lookup
(define-map beneficiary-vestings
  { beneficiary: principal }
  { vesting-ids: (list 100 uint) }
)

;; Track vesting IDs per creator for management
(define-map creator-vestings
  { creator: principal }
  { vesting-ids: (list 100 uint) }
)

;; read only functions

;; Get vesting schedule details
(define-read-only (get-vesting-schedule (vesting-id uint))
  (map-get? vesting-schedules { vesting-id: vesting-id })
)

;; Calculate vested amount at current block
(define-read-only (get-vested-amount (vesting-id uint))
  (let
    (
      (schedule (unwrap! (map-get? vesting-schedules { vesting-id: vesting-id }) err-not-found))
      (start (get start-block schedule))
      (cliff (get cliff-blocks schedule))
      (duration (get duration-blocks schedule))
      (total (get total-amount schedule))
      (current-block stacks-block-height)
    )
    (if (get revoked schedule)
      (ok (get released-amount schedule))
      (if (< current-block (+ start cliff))
        (ok u0)
        (if (>= current-block (+ start duration))
          (ok total)
          (ok (/ (* total (- current-block start)) duration))
        )
      )
    )
  )
)

;; Calculate releasable amount (vested - released)
(define-read-only (get-releasable-amount (vesting-id uint))
  (let
    (
      (schedule (unwrap! (map-get? vesting-schedules { vesting-id: vesting-id }) err-not-found))
      (vested-amount (unwrap! (get-vested-amount vesting-id) err-not-found))
      (released (get released-amount schedule))
    )
    (ok (- vested-amount released))
  )
)

;; Get all vesting IDs for a beneficiary
(define-read-only (get-beneficiary-vestings (beneficiary principal))
  (default-to
    { vesting-ids: (list) }
    (map-get? beneficiary-vestings { beneficiary: beneficiary })
  )
)

;; Get all vesting IDs created by a principal
(define-read-only (get-creator-vestings (creator principal))
  (default-to
    { vesting-ids: (list) }
    (map-get? creator-vestings { creator: creator })
  )
)

;; Get next vesting ID
(define-read-only (get-next-vesting-id)
  (ok (var-get next-vesting-id))
)

;; public functions

;; Create a new vesting schedule
(define-public (create-vesting-schedule
    (beneficiary principal)
    (start-block uint)
    (cliff-blocks uint)
    (duration-blocks uint)
    (total-amount uint)
    (revocable bool)
  )
  (let
    (
      (vesting-id (var-get next-vesting-id))
      (beneficiary-data (default-to { vesting-ids: (list) }
        (map-get? beneficiary-vestings { beneficiary: beneficiary })))
      (creator-data (default-to { vesting-ids: (list) }
        (map-get? creator-vestings { creator: tx-sender })))
    )
    ;; Validate parameters
    (asserts! (> total-amount u0) err-invalid-params)
    (asserts! (> duration-blocks u0) err-invalid-params)
    (asserts! (<= cliff-blocks duration-blocks) err-invalid-params)
    (asserts! (>= start-block stacks-block-height) err-invalid-params)

    ;; Create vesting schedule
    (map-set vesting-schedules
      { vesting-id: vesting-id }
      {
        beneficiary: beneficiary,
        start-block: start-block,
        cliff-blocks: cliff-blocks,
        duration-blocks: duration-blocks,
        total-amount: total-amount,
        released-amount: u0,
        revoked: false,
        revocable: revocable,
        creator: tx-sender
      }
    )

    ;; Update beneficiary vestings list
    (map-set beneficiary-vestings
      { beneficiary: beneficiary }
      { vesting-ids: (unwrap! (as-max-len? (append (get vesting-ids beneficiary-data) vesting-id) u100) err-invalid-params) }
    )

    ;; Update creator vestings list
    (map-set creator-vestings
      { creator: tx-sender }
      { vesting-ids: (unwrap! (as-max-len? (append (get vesting-ids creator-data) vesting-id) u100) err-invalid-params) }
    )

    ;; Increment vesting ID counter
    (var-set next-vesting-id (+ vesting-id u1))

    (ok vesting-id)
  )
)

;; Release vested credits to beneficiary
(define-public (release-credits (vesting-id uint))
  (let
    (
      (schedule (unwrap! (map-get? vesting-schedules { vesting-id: vesting-id }) err-not-found))
      (releasable (unwrap! (get-releasable-amount vesting-id) err-not-found))
    )
    ;; Only beneficiary can release
    (asserts! (is-eq tx-sender (get beneficiary schedule)) err-unauthorized)

    ;; Must have credits to release
    (asserts! (> releasable u0) err-no-credits-available)

    ;; Update released amount
    (map-set vesting-schedules
      { vesting-id: vesting-id }
      (merge schedule { released-amount: (+ (get released-amount schedule) releasable) })
    )

    (ok releasable)
  )
)

;; Revoke a vesting schedule (only if revocable and by creator)
(define-public (revoke-vesting (vesting-id uint))
  (let
    (
      (schedule (unwrap! (map-get? vesting-schedules { vesting-id: vesting-id }) err-not-found))
      (vested (unwrap! (get-vested-amount vesting-id) err-not-found))
    )
    ;; Only creator can revoke
    (asserts! (is-eq tx-sender (get creator schedule)) err-unauthorized)

    ;; Must be revocable
    (asserts! (get revocable schedule) err-unauthorized)

    ;; Cannot revoke if already revoked
    (asserts! (not (get revoked schedule)) err-already-revoked)

    ;; Mark as revoked and update released amount to current vested amount
    (map-set vesting-schedules
      { vesting-id: vesting-id }
      (merge schedule {
        revoked: true,
        released-amount: vested
      })
    )

    (ok true)
  )
)

;; Transfer vesting beneficiary (only by current beneficiary)
(define-public (transfer-beneficiary (vesting-id uint) (new-beneficiary principal))
  (let
    (
      (schedule (unwrap! (map-get? vesting-schedules { vesting-id: vesting-id }) err-not-found))
      (old-beneficiary (get beneficiary schedule))
      (old-beneficiary-data (unwrap! (map-get? beneficiary-vestings { beneficiary: old-beneficiary }) err-not-found))
      (new-beneficiary-data (default-to { vesting-ids: (list) }
        (map-get? beneficiary-vestings { beneficiary: new-beneficiary })))
    )
    ;; Only current beneficiary can transfer
    (asserts! (is-eq tx-sender old-beneficiary) err-unauthorized)

    ;; Cannot transfer if revoked
    (asserts! (not (get revoked schedule)) err-unauthorized)

    ;; Update schedule with new beneficiary
    (map-set vesting-schedules
      { vesting-id: vesting-id }
      (merge schedule { beneficiary: new-beneficiary })
    )

    ;; Remove from old beneficiary's list
    (map-set beneficiary-vestings
      { beneficiary: old-beneficiary }
      { vesting-ids: (filter is-not-vesting-id (get vesting-ids old-beneficiary-data)) }
    )

    ;; Add to new beneficiary's list
    (map-set beneficiary-vestings
      { beneficiary: new-beneficiary }
      { vesting-ids: (unwrap! (as-max-len? (append (get vesting-ids new-beneficiary-data) vesting-id) u100) err-invalid-params) }
    )

    (ok true)
  )
)

;; private functions

;; Helper function for filtering vesting IDs (used in transfer)
(define-private (is-not-vesting-id (id uint))
  (not (is-eq id (var-get next-vesting-id)))
)
