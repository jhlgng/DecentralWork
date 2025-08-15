;; DecentralWork Job Marketplace Contract
;; Clarity v2
;; Handles job postings, bidding, matching, and status tracking for freelance work

(define-constant ERR-NOT-AUTHORIZED u100)
(define-constant ERR-INVALID-JOB-ID u101)
(define-constant ERR-JOB-ALREADY-EXISTS u102)
(define-constant ERR-JOB-NOT-FOUND u103)
(define-constant ERR-INVALID-BUDGET u104)
(define-constant ERR-INVALID-DEADLINE u105)
(define-constant ERR-BID-ALREADY-PLACED u106)
(define-constant ERR-NOT-CLIENT u107)
(define-constant ERR-JOB_NOT_OPEN u108)
(define-constant ERR-INVALID-STATUS u109)
(define-constant ERR-PAUSED u110)
(define-constant ERR-ZERO-ADDRESS u111)
(define-constant ERR-INVALID-DESCRIPTION u112)
(define-constant ERR-INVALID-TIMELINE u113)
(define-constant ERR-BID_NOT_FOUND u114)

;; Contract state
(define-data-var admin principal tx-sender)
(define-data-var paused bool false)
(define-data-var next-job-id uint u1)
(define-data-var job-count uint u0)

;; Job status enums (using uint for simplicity)
(define-constant STATUS_OPEN u0) ;; Job is open for bids
(define-constant STATUS_IN_PROGRESS u1) ;; Job accepted and in progress
(define-constant STATUS_COMPLETED u2) ;; Job completed
(define-constant STATUS_CANCELLED u3) ;; Job cancelled

;; Maps
(define-map jobs uint {
  client: principal,
  description: (string-utf8 500),
  budget: uint, ;; in micro-STX or token units
  deadline: uint, ;; block height
  status: uint,
  accepted-bidder: (optional principal),
  accepted-bid-amount: (optional uint),
  accepted-timeline: (optional uint)
})

(define-map bids {job-id: uint, bidder: principal} {
  bid-amount: uint,
  timeline: uint, ;; proposed completion block height offset or days
  message: (string-utf8 300)
})

(define-map job-bid-count uint uint) ;; Count of bids per job

;; Private helpers
(define-private (is-admin)
  (is-eq tx-sender (var-get admin))
)

(define-private (ensure-not-paused)
  (asserts! (not (var-get paused)) (err ERR-PAUSED))
)

(define-private (validate-principal (addr principal))
  (asserts! (not (is-eq addr 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
)

(define-private (validate-description (desc (string-utf8 500)))
  (asserts! (> (len desc) u0) (err ERR-INVALID-DESCRIPTION))
)

(define-private (validate-budget (budget uint))
  (asserts! (> budget u0) (err ERR-INVALID-BUDGET))
)

(define-private (validate-deadline (deadline uint))
  (asserts! (> deadline block-height) (err ERR-INVALID-DEADLINE))
)

(define-private (validate-timeline (timeline uint))
  (asserts! (> timeline u0) (err ERR-INVALID-TIMELINE))
)

(define-private (is-job-open (job-id uint))
  (match (map-get? jobs job-id)
    job (is-eq (get status job) STATUS_OPEN)
    false
  )
)

(define-private (is-client (job-id uint) (caller principal))
  (match (map-get? jobs job-id)
    job (is-eq (get client job) caller)
    false
  )
)

;; Admin functions
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (validate-principal new-admin)
    (var-set admin new-admin)
    (ok true)
  )
)

(define-public (set-paused (pause bool))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (var-set paused pause)
    (ok pause)
  )
)

;; Post a new job
(define-public (post-job (description (string-utf8 500)) (budget uint) (deadline uint))
  (begin
    (ensure-not-paused)
    (validate-description description)
    (validate-budget budget)
    (validate-deadline deadline)
    (let ((job-id (var-get next-job-id)))
      (asserts! (is-none (map-get? jobs job-id)) (err ERR-JOB-ALREADY-EXISTS))
      (map-set jobs job-id {
        client: tx-sender,
        description: description,
        budget: budget,
        deadline: deadline,
        status: STATUS_OPEN,
        accepted-bidder: none,
        accepted-bid-amount: none,
        accepted-timeline: none
      })
      (map-set job-bid-count job-id u0)
      (var-set next-job-id (+ job-id u1))
      (var-set job-count (+ (var-get job-count) u1))
      (print { event: "job-posted", job-id: job-id, client: tx-sender, budget: budget })
      (ok job-id)
    )
  )
)

;; Place a bid on a job
(define-public (place-bid (job-id uint) (bid-amount uint) (timeline uint) (message (string-utf8 300)))
  (begin
    (ensure-not-paused)
    (asserts! (is-some (map-get? jobs job-id)) (err ERR-JOB-NOT-FOUND))
    (asserts! (is-job-open job-id) (err ERR-JOB_NOT_OPEN))
    (validate-budget bid-amount) ;; Reusing for bid-amount
    (validate-timeline timeline)
    (let ((bid-key {job-id: job-id, bidder: tx-sender}))
      (asserts! (is-none (map-get? bids bid-key)) (err ERR-BID_ALREADY_PLACED))
      (map-set bids bid-key {
        bid-amount: bid-amount,
        timeline: timeline,
        message: message
      })
      (map-set job-bid-count job-id (+ (default-to u0 (map-get? job-bid-count job-id)) u1))
      (print { event: "bid-placed", job-id: job-id, bidder: tx-sender, bid-amount: bid-amount })
      (ok true)
    )
  )
)

;; Accept a bid (only client)
(define-public (accept-bid (job-id uint) (bidder principal))
  (begin
    (ensure-not-paused)
    (asserts! (is-some (map-get? jobs job-id)) (err ERR-JOB-NOT-FOUND))
    (asserts! (is-client job-id tx-sender) (err ERR-NOT-CLIENT))
    (asserts! (is-job-open job-id) (err ERR-JOB_NOT_OPEN))
    (let ((bid-key {job-id: job-id, bidder: bidder}))
      (match (map-get? bids bid-key)
        bid (begin
              (map-set jobs job-id (merge (unwrap-panic (map-get? jobs job-id)) {
                status: STATUS_IN_PROGRESS,
                accepted-bidder: (some bidder),
                accepted-bid-amount: (some (get bid-amount bid)),
                accepted-timeline: (some (get timeline bid))
              }))
              (print { event: "bid-accepted", job-id: job-id, bidder: bidder, client: tx-sender })
              (ok true)
            )
        (err ERR-BID_NOT_FOUND)
      )
    )
  )
)

;; Update job status (only client or accepted bidder, depending on status)
(define-public (update-status (job-id uint) (new-status uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-some (map-get? jobs job-id)) (err ERR-JOB-NOT-FOUND))
    (asserts! (or (is-eq new-status STATUS_COMPLETED) (is-eq new-status STATUS_CANCELLED)) (err ERR-INVALID-STATUS))
    (match (map-get? jobs job-id)
      job (begin
            (if (is-eq new-status STATUS_CANCELLED)
              (asserts! (or (is-client job-id tx-sender) (is-eq (unwrap-panic (get accepted-bidder job)) tx-sender)) (err ERR-NOT-AUTHORIZED))
              (asserts! (is-eq (unwrap-panic (get accepted-bidder job)) tx-sender) (err ERR-NOT-AUTHORIZED))
            )
            (asserts! (not (is-eq (get status job) new-status)) (err ERR-INVALID-STATUS))
            (map-set jobs job-id (merge job { status: new-status }))
            (print { event: "status-updated", job-id: job-id, new-status: new-status, updater: tx-sender })
            (ok true)
          )
      (err ERR-JOB-NOT-FOUND)
    )
  )
)

;; Read-only functions
(define-read-only (get-job (job-id uint))
  (ok (map-get? jobs job-id))
)

(define-read-only (get-bid (job-id uint) (bidder principal))
  (ok (map-get? bids {job-id: job-id, bidder: bidder}))
)

(define-read-only (get-job-bid-count (job-id uint))
  (ok (default-to u0 (map-get? job-bid-count job-id)))
)

(define-read-only (get-next-job-id)
  (ok (var-get next-job-id))
)

(define-read-only (get-job-count)
  (ok (var-get job-count))
)

(define-read-only (get-admin)
  (ok (var-get admin))
)

(define-read-only (is-paused)
  (ok (var-get paused))
)

;; Additional read-only: Check if a job is open
(define-read-only (check-job-open (job-id uint))
  (ok (is-job-open job-id))
)

;; Additional read-only: Get job status
(define-read-only (get-job-status (job-id uint))
  (match (map-get? jobs job-id)
    job (ok (get status job))
    (err ERR-JOB-NOT-FOUND)
  )
)

;; Additional helper: Validate if caller can update status
(define-private (can-update-status (job-id uint) (new-status uint) (caller principal))
  (match (map-get? jobs job-id)
    job (if (is-eq new-status STATUS_CANCELLED)
          (or (is-eq (get client job) caller) (is-some (get accepted-bidder job)) (is-eq (unwrap! (get accepted-bidder job) false) caller))
          (and (is-some (get accepted-bidder job)) (is-eq (unwrap! (get accepted-bidder job) false) caller))
        )
    false
  )
)