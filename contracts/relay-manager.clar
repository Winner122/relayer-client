;; Relayer Client Contract
;; Manages cross-chain message relaying and verification

;; Error Codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-RELAY-REQUEST (err u101))
(define-constant ERR-RELAY-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-STAKE (err u103))
(define-constant ERR-RELAY-ALREADY-PROCESSED (err u104))

;; Constants
(define-constant RELAY-STAKE-AMOUNT u1000000) ;; 1 STX minimum stake
(define-constant MAX-RELAY-TTL u144) ;; 24 hours (assuming ~10 min blocks)
(define-constant RELAY-FEE-PERCENT u5) ;; 5% relay fee

;; Data Maps
(define-data-var relay-nonce uint u0)
(define-data-var platform-admin principal tx-sender)

;; Relay Request Structure
(define-map relay-requests
  uint ;; relay-id
  {
    sender: principal,
    source-chain: (string-ascii 50),
    destination-chain: (string-ascii 50),
    message-hash: (buff 32),
    stake: uint,
    timestamp: uint,
    status: (string-ascii 20) ;; pending, completed, failed
  }
)

;; Relay Proofs
(define-map relay-proofs
  uint ;; relay-id
  {
    relayer: principal,
    proof-hash: (buff 32),
    verification-timestamp: uint
  }
)

;; Private Functions

;; Validate relay request parameters
(define-private (validate-relay-request 
  (source-chain (string-ascii 50)) 
  (destination-chain (string-ascii 50))
  (message-hash (buff 32))
)
  (begin
    (asserts! (> (len source-chain) u0) (err ERR-INVALID-RELAY-REQUEST))
    (asserts! (> (len destination-chain) u0) (err ERR-INVALID-RELAY-REQUEST))
    (asserts! (not (is-eq source-chain destination-chain)) (err ERR-INVALID-RELAY-REQUEST))
    (ok true)
  )
)

;; Calculate relay fee
(define-private (calculate-relay-fee (amount uint))
  (/ (* amount RELAY-FEE-PERCENT) u100)
)

;; Read-Only Functions

;; Get relay request details
(define-read-only (get-relay-request (relay-id uint))
  (match (map-get? relay-requests relay-id)
    request (ok request)
    (err ERR-RELAY-NOT-FOUND)
  )
)

;; Public Functions

;; Create a new relay request
(define-public (create-relay-request
  (source-chain (string-ascii 50))
  (destination-chain (string-ascii 50))
  (message-hash (buff 32))
  (stake uint)
)
  (let (
    (relay-id (+ (var-get relay-nonce) u1))
  )
    ;; Validate request parameters
    (try! (validate-relay-request source-chain destination-chain message-hash))

    ;; Check stake requirement
    (asserts! (>= stake RELAY-STAKE-AMOUNT) (err ERR-INSUFFICIENT-STAKE))

    ;; Transfer stake to contract
    (try! (stx-transfer? stake tx-sender (as-contract tx-sender)))

    ;; Create relay request
    (map-set relay-requests relay-id {
      sender: tx-sender,
      source-chain: source-chain,
      destination-chain: destination-chain,
      message-hash: message-hash,
      stake: stake,
      timestamp: block-height,
      status: "pending"
    })

    ;; Increment relay nonce
    (var-set relay-nonce relay-id)

    (ok relay-id)
  )
)

;; Submit relay proof
(define-public (submit-relay-proof 
  (relay-id uint)
  (proof-hash (buff 32))
)
  (match (map-get? relay-requests relay-id)
    request
      (begin
        ;; Check relay is still pending and not expired
        (asserts! (is-eq (get status request) "pending") (err ERR-RELAY-ALREADY-PROCESSED))
        (asserts! (< (- block-height (get timestamp request)) MAX-RELAY-TTL) (err ERR-INVALID-RELAY-REQUEST))

        ;; Calculate relay fee
        (let (
          (relay-fee (calculate-relay-fee (get stake request)))
          (relayer-reward (- (get stake request) relay-fee))
        )
          ;; Submit proof
          (map-set relay-proofs relay-id {
            relayer: tx-sender,
            proof-hash: proof-hash,
            verification-timestamp: block-height
          })

          ;; Update relay request status
          (map-set relay-requests relay-id (merge request {
            status: "completed"
          }))

          ;; Transfer reward to relayer
          (try! (as-contract (stx-transfer? relayer-reward tx-sender (get sender request))))

          (ok true)
        )
      )
    (err ERR-RELAY-NOT-FOUND)
  )
)

;; Admin function to transfer ownership
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get platform-admin)) (err ERR-NOT-AUTHORIZED))
    (var-set platform-admin new-admin)
    (ok true)
  )
)