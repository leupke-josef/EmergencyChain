;; title: EmergencyChain
;; version: 1.0.0
;; summary: Crisis coordination voting contract for time-critical decision-making
;; description: Features accelerated voting windows and oracle-verified emergency authorization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-emergency-not-found (err u102))
(define-constant err-voting-closed (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-invalid-severity (err u105))
(define-constant err-emergency-not-active (err u106))
(define-constant err-oracle-not-authorized (err u107))
(define-constant err-emergency-already-resolved (err u108))

;; Severity levels for emergencies
(define-constant severity-low u1)
(define-constant severity-medium u2)
(define-constant severity-high u3)
(define-constant severity-critical u4)

;; Voting windows (in blocks) based on severity
(define-constant voting-window-low u144) ;; ~24 hours
(define-constant voting-window-medium u72) ;; ~12 hours
(define-constant voting-window-high u36) ;; ~6 hours
(define-constant voting-window-critical u12) ;; ~2 hours

;; Data variables
(define-data-var emergency-nonce uint u0)
(define-data-var quorum-percentage uint u51) ;; 51% default quorum

;; Data maps
(define-map authorized-oracles principal bool)
(define-map authorized-voters principal bool)

(define-map emergencies
  uint
  {
    creator: principal,
    title: (string-ascii 256),
    description: (string-utf8 1024),
    severity: uint,
    created-at: uint,
    voting-deadline: uint,
    yes-votes: uint,
    no-votes: uint,
    total-voters: uint,
    is-active: bool,
    is-resolved: bool,
    oracle-verified: bool,
    oracle-verifier: (optional principal),
    resolution: (optional bool)
  }
)

(define-map votes
  { emergency-id: uint, voter: principal }
  { vote: bool, voted-at: uint }
)

;; Authorization functions
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-oracles oracle true))
  )
)

(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-oracles oracle))
  )
)

(define-public (add-voter (voter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-voters voter true))
  )
)

(define-public (remove-voter (voter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-voters voter))
  )
)

(define-public (set-quorum-percentage (new-quorum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= new-quorum u1) (<= new-quorum u100)) err-invalid-severity)
    (ok (var-set quorum-percentage new-quorum))
  )
)

;; Emergency creation
(define-public (create-emergency
    (title (string-ascii 256))
    (description (string-utf8 1024))
    (severity uint))
  (let
    (
      (emergency-id (+ (var-get emergency-nonce) u1))
      (voting-window (get-voting-window severity))
      (deadline (+ stacks-block-height voting-window))
    )
    (asserts! (is-authorized-voter tx-sender) err-not-authorized)
    (asserts! (is-valid-severity severity) err-invalid-severity)

    (map-set emergencies emergency-id
      {
        creator: tx-sender,
        title: title,
        description: description,
        severity: severity,
        created-at: stacks-block-height,
        voting-deadline: deadline,
        yes-votes: u0,
        no-votes: u0,
        total-voters: u0,
        is-active: true,
        is-resolved: false,
        oracle-verified: false,
        oracle-verifier: none,
        resolution: none
      }
    )

    (var-set emergency-nonce emergency-id)
    (ok emergency-id)
  )
)

;; Oracle verification
(define-public (oracle-verify-emergency (emergency-id uint))
  (let
    (
      (emergency (unwrap! (map-get? emergencies emergency-id) err-emergency-not-found))
    )
    (asserts! (is-authorized-oracle tx-sender) err-oracle-not-authorized)
    (asserts! (get is-active emergency) err-emergency-not-active)

    (ok (map-set emergencies emergency-id
      (merge emergency {
        oracle-verified: true,
        oracle-verifier: (some tx-sender)
      })
    ))
  )
)

;; Voting
(define-public (cast-vote (emergency-id uint) (vote-yes bool))
  (let
    (
      (emergency (unwrap! (map-get? emergencies emergency-id) err-emergency-not-found))
      (voter-record (map-get? votes { emergency-id: emergency-id, voter: tx-sender }))
    )
    (asserts! (is-authorized-voter tx-sender) err-not-authorized)
    (asserts! (get is-active emergency) err-emergency-not-active)
    (asserts! (<= stacks-block-height (get voting-deadline emergency)) err-voting-closed)
    (asserts! (is-none voter-record) err-already-voted)

    ;; Record the vote
    (map-set votes
      { emergency-id: emergency-id, voter: tx-sender }
      { vote: vote-yes, voted-at: stacks-block-height }
    )

    ;; Update vote counts
    (ok (map-set emergencies emergency-id
      (merge emergency {
        yes-votes: (if vote-yes (+ (get yes-votes emergency) u1) (get yes-votes emergency)),
        no-votes: (if vote-yes (get no-votes emergency) (+ (get no-votes emergency) u1)),
        total-voters: (+ (get total-voters emergency) u1)
      })
    ))
  )
)

;; Resolve emergency
(define-public (resolve-emergency (emergency-id uint))
  (let
    (
      (emergency (unwrap! (map-get? emergencies emergency-id) err-emergency-not-found))
      (yes-votes (get yes-votes emergency))
      (no-votes (get no-votes emergency))
      (total-votes (get total-voters emergency))
      (quorum (var-get quorum-percentage))
      (votes-needed (/ (* total-votes quorum) u100))
      (approved (>= yes-votes votes-needed))
    )
    (asserts! (get is-active emergency) err-emergency-not-active)
    (asserts! (not (get is-resolved emergency)) err-emergency-already-resolved)
    (asserts! (> stacks-block-height (get voting-deadline emergency)) err-voting-closed)

    (ok (map-set emergencies emergency-id
      (merge emergency {
        is-active: false,
        is-resolved: true,
        resolution: (some approved)
      })
    ))
  )
)

;; Emergency override (for critical situations with oracle verification)
(define-public (emergency-override (emergency-id uint) (approve bool))
  (let
    (
      (emergency (unwrap! (map-get? emergencies emergency-id) err-emergency-not-found))
    )
    (asserts! (is-authorized-oracle tx-sender) err-oracle-not-authorized)
    (asserts! (get oracle-verified emergency) err-not-authorized)
    (asserts! (is-eq (get severity emergency) severity-critical) err-invalid-severity)
    (asserts! (get is-active emergency) err-emergency-not-active)

    (ok (map-set emergencies emergency-id
      (merge emergency {
        is-active: false,
        is-resolved: true,
        resolution: (some approve)
      })
    ))
  )
)

;; Read-only functions
(define-read-only (get-emergency (emergency-id uint))
  (ok (map-get? emergencies emergency-id))
)

(define-read-only (get-vote (emergency-id uint) (voter principal))
  (ok (map-get? votes { emergency-id: emergency-id, voter: voter }))
)

(define-read-only (is-authorized-oracle (oracle principal))
  (default-to false (map-get? authorized-oracles oracle))
)

(define-read-only (is-authorized-voter (voter principal))
  (or
    (is-eq voter contract-owner)
    (default-to false (map-get? authorized-voters voter))
  )
)

(define-read-only (get-current-emergency-nonce)
  (ok (var-get emergency-nonce))
)

(define-read-only (get-quorum-percentage)
  (ok (var-get quorum-percentage))
)

(define-read-only (is-voting-open (emergency-id uint))
  (match (map-get? emergencies emergency-id)
    emergency (ok (and
      (get is-active emergency)
      (<= stacks-block-height (get voting-deadline emergency))
    ))
    (err err-emergency-not-found)
  )
)

(define-read-only (get-vote-status (emergency-id uint))
  (match (map-get? emergencies emergency-id)
    emergency (ok {
      yes-votes: (get yes-votes emergency),
      no-votes: (get no-votes emergency),
      total-voters: (get total-voters emergency),
      voting-deadline: (get voting-deadline emergency),
      is-active: (get is-active emergency),
      oracle-verified: (get oracle-verified emergency)
    })
    (err err-emergency-not-found)
  )
)

;; Private functions
(define-private (get-voting-window (severity uint))
  (if (is-eq severity severity-critical)
    voting-window-critical
    (if (is-eq severity severity-high)
      voting-window-high
      (if (is-eq severity severity-medium)
        voting-window-medium
        voting-window-low
      )
    )
  )
)

(define-private (is-valid-severity (severity uint))
  (or
    (is-eq severity severity-low)
    (or
      (is-eq severity severity-medium)
      (or
        (is-eq severity severity-high)
        (is-eq severity severity-critical)
      )
    )
  )
)

;; Initialize contract owner as authorized voter and oracle
(map-set authorized-voters contract-owner true)
(map-set authorized-oracles contract-owner true)
