;; title: verbosity-violation-detector
;; version: 1.0.0
;; summary: Detects and flags AI responses that exceed token budget limits
;; description: This contract monitors AI responses for verbosity violations,
;;              tracking token usage against requested budgets and maintaining
;;              violation history for compliance reporting.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PARAMETERS (err u101))
(define-constant ERR-VIOLATION-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-THRESHOLD (err u104))
(define-constant DEFAULT-VIOLATION-MULTIPLIER u10) ;; 10x threshold

;; Data Variables
(define-data-var violation-counter uint u0)
(define-data-var violation-threshold-multiplier uint DEFAULT-VIOLATION-MULTIPLIER)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map violations
  { violation-id: uint }
  {
    response-id: (string-ascii 64),
    reporter: principal,
    requested-tokens: uint,
    actual-tokens: uint,
    excess-ratio: uint,
    timestamp: uint,
    severity: (string-ascii 16),
    resolved: bool
  }
)

(define-map user-violations
  { user: principal }
  {
    total-violations: uint,
    last-violation-id: uint,
    first-violation-timestamp: uint
  }
)

(define-map response-violations
  { response-id: (string-ascii 64) }
  { violation-id: uint, flagged: bool }
)

;; Private Functions

(define-private (calculate-excess-ratio (requested uint) (actual uint))
  (if (> requested u0)
    (/ (* actual u100) requested)
    u0
  )
)

(define-private (determine-severity (excess-ratio uint))
  (if (>= excess-ratio u1000) ;; 10x or more
    "critical"
    (if (>= excess-ratio u500) ;; 5x or more
      "high"
      (if (>= excess-ratio u300) ;; 3x or more
        "medium"
        "low"
      )
    )
  )
)

(define-private (update-user-violation-stats (user principal) (violation-id uint) (timestamp uint))
  (let
    (
      (current-stats (default-to
        { total-violations: u0, last-violation-id: u0, first-violation-timestamp: timestamp }
        (map-get? user-violations { user: user })
      ))
    )
    (map-set user-violations
      { user: user }
      {
        total-violations: (+ (get total-violations current-stats) u1),
        last-violation-id: violation-id,
        first-violation-timestamp: (get first-violation-timestamp current-stats)
      }
    )
  )
)

;; Public Functions

(define-public (report-violation (response-id (string-ascii 64)) (requested-tokens uint) (actual-tokens uint) (timestamp uint))
  (let
    (
      (violation-id (+ (var-get violation-counter) u1))
      (excess-ratio (calculate-excess-ratio requested-tokens actual-tokens))
      (severity (determine-severity excess-ratio))
      (threshold-multiplier (var-get violation-threshold-multiplier))
    )
    ;; Validate inputs
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (> actual-tokens requested-tokens) ERR-INVALID-PARAMETERS)
    (asserts! (> requested-tokens u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len response-id) u0) ERR-INVALID-PARAMETERS)
    
    ;; Check if response already flagged
    (asserts! (is-none (map-get? response-violations { response-id: response-id }))
      ERR-ALREADY-EXISTS)
    
    ;; Check if violation meets threshold
    (asserts! (>= excess-ratio (* threshold-multiplier u10)) ERR-INVALID-THRESHOLD)
    
    ;; Store violation
    (map-set violations
      { violation-id: violation-id }
      {
        response-id: response-id,
        reporter: tx-sender,
        requested-tokens: requested-tokens,
        actual-tokens: actual-tokens,
        excess-ratio: excess-ratio,
        timestamp: timestamp,
        severity: severity,
        resolved: false
      }
    )
    
    ;; Link response to violation
    (map-set response-violations
      { response-id: response-id }
      { violation-id: violation-id, flagged: true }
    )
    
    ;; Update user stats
    (update-user-violation-stats tx-sender violation-id timestamp)
    
    ;; Increment counter
    (var-set violation-counter violation-id)
    
    (ok violation-id)
  )
)

(define-public (resolve-violation (violation-id uint))
  (let
    (
      (violation (unwrap! (map-get? violations { violation-id: violation-id })
        ERR-VIOLATION-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (get resolved violation)) ERR-INVALID-PARAMETERS)
    
    (map-set violations
      { violation-id: violation-id }
      (merge violation { resolved: true })
    )
    
    (ok true)
  )
)

(define-public (update-threshold-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-multiplier u1) (<= new-multiplier u100)) ERR-INVALID-PARAMETERS)
    (var-set violation-threshold-multiplier new-multiplier)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-Only Functions

(define-read-only (get-violation (violation-id uint))
  (map-get? violations { violation-id: violation-id })
)

(define-read-only (get-violation-by-response (response-id (string-ascii 64)))
  (match (map-get? response-violations { response-id: response-id })
    violation-link (map-get? violations { violation-id: (get violation-id violation-link) })
    none
  )
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-violations { user: user })
)

(define-read-only (get-total-violations)
  (ok (var-get violation-counter))
)

(define-read-only (get-threshold-multiplier)
  (ok (var-get violation-threshold-multiplier))
)

(define-read-only (is-response-flagged (response-id (string-ascii 64)))
  (match (map-get? response-violations { response-id: response-id })
    violation-link (ok (get flagged violation-link))
    (ok false)
  )
)

(define-read-only (check-would-violate (requested-tokens uint) (actual-tokens uint))
  (let
    (
      (excess-ratio (calculate-excess-ratio requested-tokens actual-tokens))
      (threshold (* (var-get violation-threshold-multiplier) u10))
    )
    (ok (>= excess-ratio threshold))
  )
)

(define-read-only (is-paused)
  (ok (var-get contract-paused))
)

