;; title: tldr-autosummarizer
;; version: 1.0.0
;; summary: Stores and manages concise summaries for verbose AI responses
;; description: This contract provides functionality to add, update, and retrieve
;;              one-liner summaries that capture the essence of verbose responses,
;;              making it easy to quickly understand the core answer.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-PARAMETERS (err u201))
(define-constant ERR-SUMMARY-NOT-FOUND (err u202))
(define-constant ERR-ALREADY-EXISTS (err u203))
(define-constant ERR-SUMMARY-TOO-LONG (err u204))
(define-constant MAX-SUMMARY-LENGTH u256)
(define-constant MAX-RESPONSE-ID-LENGTH u64)

;; Data Variables
(define-data-var summary-counter uint u0)
(define-data-var contract-paused bool false)
(define-data-var require-verification bool false)

;; Data Maps
(define-map summaries
  { summary-id: uint }
  {
    response-id: (string-ascii 64),
    original-length: uint,
    summary-text: (string-utf8 256),
    summary-length: uint,
    compression-ratio: uint,
    author: principal,
    created-at: uint,
    updated-at: uint,
    version: uint,
    verified: bool
  }
)

(define-map response-to-summary
  { response-id: (string-ascii 64) }
  { summary-id: uint, has-summary: bool }
)

(define-map author-summaries
  { author: principal }
  {
    total-summaries: uint,
    last-summary-id: uint,
    first-summary-timestamp: uint
  }
)

(define-map summary-ratings
  { summary-id: uint }
  {
    helpful-count: uint,
    not-helpful-count: uint,
    total-ratings: uint
  }
)

;; Private Functions

(define-private (calculate-compression-ratio (original-length uint) (summary-length uint))
  (if (> summary-length u0)
    (/ (* original-length u100) summary-length)
    u0
  )
)

(define-private (update-author-stats (author principal) (summary-id uint) (timestamp uint))
  (let
    (
      (current-stats (default-to
        { total-summaries: u0, last-summary-id: u0, first-summary-timestamp: timestamp }
        (map-get? author-summaries { author: author })
      ))
    )
    (map-set author-summaries
      { author: author }
      {
        total-summaries: (+ (get total-summaries current-stats) u1),
        last-summary-id: summary-id,
        first-summary-timestamp: (get first-summary-timestamp current-stats)
      }
    )
  )
)

(define-private (initialize-ratings (summary-id uint))
  (map-set summary-ratings
    { summary-id: summary-id }
    {
      helpful-count: u0,
      not-helpful-count: u0,
      total-ratings: u0
    }
  )
)

;; Public Functions

(define-public (add-summary (response-id (string-ascii 64)) (summary-text (string-utf8 256)) (original-length uint) (timestamp uint))
  (let
    (
      (summary-id (+ (var-get summary-counter) u1))
      (summary-length (len summary-text))
      (compression-ratio (calculate-compression-ratio original-length summary-length))
    )
    ;; Validate inputs
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len response-id) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> summary-length u0) ERR-INVALID-PARAMETERS)
    (asserts! (<= summary-length MAX-SUMMARY-LENGTH) ERR-SUMMARY-TOO-LONG)
    (asserts! (> original-length u0) ERR-INVALID-PARAMETERS)
    (asserts! (> original-length summary-length) ERR-INVALID-PARAMETERS)
    
    ;; Check if summary already exists for this response
    (asserts! (is-none (map-get? response-to-summary { response-id: response-id }))
      ERR-ALREADY-EXISTS)
    
    ;; Store summary
    (map-set summaries
      { summary-id: summary-id }
      {
        response-id: response-id,
        original-length: original-length,
        summary-text: summary-text,
        summary-length: summary-length,
        compression-ratio: compression-ratio,
        author: tx-sender,
        created-at: timestamp,
        updated-at: timestamp,
        version: u1,
        verified: (not (var-get require-verification))
      }
    )
    
    ;; Link response to summary
    (map-set response-to-summary
      { response-id: response-id }
      { summary-id: summary-id, has-summary: true }
    )
    
    ;; Initialize ratings
    (initialize-ratings summary-id)
    
    ;; Update author stats
    (update-author-stats tx-sender summary-id timestamp)
    
    ;; Increment counter
    (var-set summary-counter summary-id)
    
    (ok summary-id)
  )
)

(define-public (update-summary (summary-id uint) (new-summary-text (string-utf8 256)) (timestamp uint))
  (let
    (
      (summary (unwrap! (map-get? summaries { summary-id: summary-id })
        ERR-SUMMARY-NOT-FOUND))
      (new-summary-length (len new-summary-text))
      (new-compression-ratio (calculate-compression-ratio
        (get original-length summary)
        new-summary-length))
    )
    ;; Validate
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq tx-sender (get author summary)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-summary-length u0) ERR-INVALID-PARAMETERS)
    (asserts! (<= new-summary-length MAX-SUMMARY-LENGTH) ERR-SUMMARY-TOO-LONG)
    
    ;; Update summary
    (map-set summaries
      { summary-id: summary-id }
      (merge summary {
        summary-text: new-summary-text,
        summary-length: new-summary-length,
        compression-ratio: new-compression-ratio,
        updated-at: timestamp,
        version: (+ (get version summary) u1),
        verified: (not (var-get require-verification))
      })
    )
    
    (ok true)
  )
)

(define-public (rate-summary (summary-id uint) (is-helpful bool))
  (let
    (
      (ratings (unwrap! (map-get? summary-ratings { summary-id: summary-id })
        ERR-SUMMARY-NOT-FOUND))
    )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    
    (if is-helpful
      (map-set summary-ratings
        { summary-id: summary-id }
        {
          helpful-count: (+ (get helpful-count ratings) u1),
          not-helpful-count: (get not-helpful-count ratings),
          total-ratings: (+ (get total-ratings ratings) u1)
        }
      )
      (map-set summary-ratings
        { summary-id: summary-id }
        {
          helpful-count: (get helpful-count ratings),
          not-helpful-count: (+ (get not-helpful-count ratings) u1),
          total-ratings: (+ (get total-ratings ratings) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (verify-summary (summary-id uint))
  (let
    (
      (summary (unwrap! (map-get? summaries { summary-id: summary-id })
        ERR-SUMMARY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    (map-set summaries
      { summary-id: summary-id }
      (merge summary { verified: true })
    )
    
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

(define-public (toggle-require-verification)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set require-verification (not (var-get require-verification)))
    (ok (var-get require-verification))
  )
)

;; Read-Only Functions

(define-read-only (get-summary (summary-id uint))
  (map-get? summaries { summary-id: summary-id })
)

(define-read-only (get-summary-by-response (response-id (string-ascii 64)))
  (match (map-get? response-to-summary { response-id: response-id })
    summary-link (map-get? summaries { summary-id: (get summary-id summary-link) })
    none
  )
)

(define-read-only (get-summary-text (summary-id uint))
  (match (map-get? summaries { summary-id: summary-id })
    summary (ok (get summary-text summary))
    ERR-SUMMARY-NOT-FOUND
  )
)

(define-read-only (get-author-stats (author principal))
  (map-get? author-summaries { author: author })
)

(define-read-only (get-total-summaries)
  (ok (var-get summary-counter))
)

(define-read-only (has-summary (response-id (string-ascii 64)))
  (match (map-get? response-to-summary { response-id: response-id })
    summary-link (ok (get has-summary summary-link))
    (ok false)
  )
)

(define-read-only (get-ratings (summary-id uint))
  (map-get? summary-ratings { summary-id: summary-id })
)

(define-read-only (get-helpfulness-ratio (summary-id uint))
  (match (map-get? summary-ratings { summary-id: summary-id })
    ratings
      (if (> (get total-ratings ratings) u0)
        (ok (/ (* (get helpful-count ratings) u100) (get total-ratings ratings)))
        (ok u0)
      )
    ERR-SUMMARY-NOT-FOUND
  )
)

(define-read-only (is-paused)
  (ok (var-get contract-paused))
)

(define-read-only (requires-verification)
  (ok (var-get require-verification))
)

