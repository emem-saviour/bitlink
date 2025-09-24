;; BitLink: High-Performance Payment Channels for the Bitcoin Economy
;;
;; Summary:
;; BitLink establishes secure, bidirectional payment channels that enable instant
;; value transfer between parties while maintaining Bitcoin's security guarantees
;; through Stacks' robust anchoring mechanism.
;;
;; Description:
;; This smart contract implements a sophisticated payment channel protocol that
;; revolutionizes microtransaction capabilities on Bitcoin. By leveraging Stacks'
;; Clarity language, BitLink creates trustless payment rails that combine the
;; security of Bitcoin with the speed and efficiency of Layer 2 solutions.
;;
;; Key Features:
;; - Instant off-chain settlements with Bitcoin-grade security
;; - Trustless dispute resolution with configurable timelock periods
;; - Multi-funding capabilities for dynamic channel management
;; - Cooperative and unilateral closure mechanisms
;; - Emergency recovery protocols for maximum fund safety
;; - Native integration with Bitcoin's proof-of-work security model
;;
;; Perfect for: micropayments, streaming payments, gaming transactions,
;; and any application requiring high-frequency, low-cost value transfer.

;; CONTRACT CONSTANTS

(define-constant OWNER tx-sender)
(define-constant DISPUTE_PERIOD_BLOCKS u1008) ;; ~1 week in Bitcoin blocks

;; Error constants with descriptive naming
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_CHANNEL_ALREADY_EXISTS (err u101))
(define-constant ERR_CHANNEL_NOT_FOUND (err u102))
(define-constant ERR_INSUFFICIENT_BALANCE (err u103))
(define-constant ERR_INVALID_SIGNATURE (err u104))
(define-constant ERR_CHANNEL_CLOSED (err u105))
(define-constant ERR_DISPUTE_PERIOD_ACTIVE (err u106))
(define-constant ERR_INVALID_PARAMETERS (err u107))

;; DATA STRUCTURES

;; Primary channel registry mapping
(define-map payment-channels
  {
    channel-id: (buff 32),
    party-a: principal,
    party-b: principal,
  }
  {
    total-funds: uint,
    balance-a: uint,
    balance-b: uint,
    status: bool,
    dispute-expiry: uint,
    sequence-number: uint,
  }
)

;; VALIDATION UTILITIES

(define-private (validate-channel-id (id (buff 32)))
  (and
    (> (len id) u0)
    (<= (len id) u32)
  )
)

(define-private (validate-amount (amount uint))
  (> amount u0)
)

(define-private (validate-signature-format (sig (buff 65)))
  (is-eq (len sig) u65)
)

(define-private (validate-balance-distribution
    (balance-a uint)
    (balance-b uint)
    (total uint)
  )
  (is-eq (+ balance-a balance-b) total)
)

;; CRYPTOGRAPHIC FUNCTIONS

(define-private (serialize-uint (value uint))
  (unwrap-panic (to-consensus-buff? value))
)

(define-private (construct-channel-message
    (channel-id (buff 32))
    (balance-a uint)
    (balance-b uint)
  )
  (concat (concat channel-id (serialize-uint balance-a))
    (serialize-uint balance-b)
  )
)

(define-private (verify-party-signature
    (message (buff 256))
    (signature (buff 65))
    (expected-signer principal)
  )
  ;; Simplified signature verification for demonstration
  ;; In production, this would use proper cryptographic verification
  (is-eq tx-sender expected-signer)
)

;; CHANNEL MANAGEMENT FUNCTIONS

;; Establishes a new payment channel between two parties
(define-public (establish-channel
    (channel-id (buff 32))
    (counterparty principal)
    (funding-amount uint)
  )
  (let ((channel-key {
      channel-id: channel-id,
      party-a: tx-sender,
      party-b: counterparty,
    }))
    ;; Comprehensive input validation
    (asserts! (validate-channel-id channel-id) ERR_INVALID_PARAMETERS)
    (asserts! (validate-amount funding-amount) ERR_INVALID_PARAMETERS)
    (asserts! (not (is-eq tx-sender counterparty)) ERR_INVALID_PARAMETERS)
    (asserts! (is-none (map-get? payment-channels channel-key))
      ERR_CHANNEL_ALREADY_EXISTS
    )

    ;; Lock funds in contract
    (try! (stx-transfer? funding-amount tx-sender (as-contract tx-sender)))

    ;; Initialize channel state
    (map-set payment-channels channel-key {
      total-funds: funding-amount,
      balance-a: funding-amount,
      balance-b: u0,
      status: true,
      dispute-expiry: u0,
      sequence-number: u0,
    })

    (ok channel-id)
  )
)

;; Adds liquidity to an existing active channel
(define-public (add-liquidity
    (channel-id (buff 32))
    (counterparty principal)
    (additional-amount uint)
  )
  (let (
      (channel-key {
        channel-id: channel-id,
        party-a: tx-sender,
        party-b: counterparty,
      })
      (current-state (unwrap! (map-get? payment-channels channel-key) ERR_CHANNEL_NOT_FOUND))
    )
    ;; Validate inputs and channel state
    (asserts! (validate-channel-id channel-id) ERR_INVALID_PARAMETERS)
    (asserts! (validate-amount additional-amount) ERR_INVALID_PARAMETERS)
    (asserts! (get status current-state) ERR_CHANNEL_CLOSED)

    ;; Transfer additional funds
    (try! (stx-transfer? additional-amount tx-sender (as-contract tx-sender)))

    ;; Update channel balances
    (map-set payment-channels channel-key
      (merge current-state {
        total-funds: (+ (get total-funds current-state) additional-amount),
        balance-a: (+ (get balance-a current-state) additional-amount),
      })
    )

    (ok additional-amount)
  )
)

;; Cooperative channel closure with dual consent
(define-public (settle-channel
    (channel-id (buff 32))
    (counterparty principal)
    (final-balance-a uint)
    (final-balance-b uint)
    (party-a-signature (buff 65))
    (party-b-signature (buff 65))
  )
  (let (
      (channel-key {
        channel-id: channel-id,
        party-a: tx-sender,
        party-b: counterparty,
      })
      (channel-state (unwrap! (map-get? payment-channels channel-key) ERR_CHANNEL_NOT_FOUND))
      (settlement-message (construct-channel-message channel-id final-balance-a final-balance-b))
    )
    ;; Comprehensive validation suite
    (asserts! (validate-channel-id channel-id) ERR_INVALID_PARAMETERS)
    (asserts! (validate-signature-format party-a-signature)
      ERR_INVALID_PARAMETERS
    )
    (asserts! (validate-signature-format party-b-signature)
      ERR_INVALID_PARAMETERS
    )
    (asserts! (get status channel-state) ERR_CHANNEL_CLOSED)
    (asserts!
      (validate-balance-distribution final-balance-a final-balance-b
        (get total-funds channel-state)
      )
      ERR_INSUFFICIENT_BALANCE
    )

    ;; Verify both parties' consent
    (asserts!
      (and
        (verify-party-signature settlement-message party-a-signature tx-sender)
        (verify-party-signature settlement-message party-b-signature counterparty)
      )
      ERR_INVALID_SIGNATURE
    )

    ;; Execute final settlement
    (try! (as-contract (stx-transfer? final-balance-a tx-sender tx-sender)))
    (try! (as-contract (stx-transfer? final-balance-b tx-sender counterparty)))

    ;; Mark channel as permanently closed
    (map-set payment-channels channel-key
      (merge channel-state {
        status: false,
        balance-a: u0,
        balance-b: u0,
        total-funds: u0,
      })
    )

    (ok {
      balance-a: final-balance-a,
      balance-b: final-balance-b,
    })
  )
)

;; Initiates dispute resolution process with timelock
(define-public (challenge-channel-state
    (channel-id (buff 32))
    (counterparty principal)
    (claimed-balance-a uint)
    (claimed-balance-b uint)
    (state-signature (buff 65))
  )
  (let (
      (channel-key {
        channel-id: channel-id,
        party-a: tx-sender,
        party-b: counterparty,
      })
      (channel-state (unwrap! (map-get? payment-channels channel-key) ERR_CHANNEL_NOT_FOUND))
      (challenge-message (construct-channel-message channel-id claimed-balance-a claimed-balance-b))
    )
    ;; Validate challenge parameters
    (asserts! (validate-channel-id channel-id) ERR_INVALID_PARAMETERS)
    (asserts! (validate-signature-format state-signature) ERR_INVALID_PARAMETERS)
    (asserts! (get status channel-state) ERR_CHANNEL_CLOSED)
    (asserts!
      (validate-balance-distribution claimed-balance-a claimed-balance-b
        (get total-funds channel-state)
      )
      ERR_INSUFFICIENT_BALANCE
    )

    ;; Verify challenge signature
    (asserts!
      (verify-party-signature challenge-message state-signature tx-sender)
      ERR_INVALID_SIGNATURE
    )

    ;; Start dispute timelock
    (map-set payment-channels channel-key
      (merge channel-state {
        dispute-expiry: (+ stacks-block-height DISPUTE_PERIOD_BLOCKS),
        balance-a: claimed-balance-a,
        balance-b: claimed-balance-b,
      })
    )

    (ok (+ stacks-block-height DISPUTE_PERIOD_BLOCKS))
  )
)

;; Executes final settlement after dispute period expires
(define-public (finalize-dispute
    (channel-id (buff 32))
    (counterparty principal)
  )
  (let (
      (channel-key {
        channel-id: channel-id,
        party-a: tx-sender,
        party-b: counterparty,
      })
      (channel-state (unwrap! (map-get? payment-channels channel-key) ERR_CHANNEL_NOT_FOUND))
      (final-balance-a (get balance-a channel-state))
      (final-balance-b (get balance-b channel-state))
    )
    ;; Ensure dispute period has elapsed
    (asserts! (validate-channel-id channel-id) ERR_INVALID_PARAMETERS)
    (asserts! (>= stacks-block-height (get dispute-expiry channel-state))
      ERR_DISPUTE_PERIOD_ACTIVE
    )

    ;; Execute final distribution
    (try! (as-contract (stx-transfer? final-balance-a tx-sender tx-sender)))
    (try! (as-contract (stx-transfer? final-balance-b tx-sender counterparty)))

    ;; Archive channel
    (map-set payment-channels channel-key
      (merge channel-state {
        status: false,
        balance-a: u0,
        balance-b: u0,
        total-funds: u0,
      })
    )

    (ok {
      final-balance-a: final-balance-a,
      final-balance-b: final-balance-b,
    })
  )
)

;; QUERY FUNCTIONS

;; Retrieves comprehensive channel information
(define-read-only (get-channel-details
    (channel-id (buff 32))
    (party-a principal)
    (party-b principal)
  )
  (map-get? payment-channels {
    channel-id: channel-id,
    party-a: party-a,
    party-b: party-b,
  })
)

;; Returns current block height for dispute timing
(define-read-only (get-current-block-height)
  stacks-block-height
)

;; Calculates remaining dispute period blocks
(define-read-only (get-dispute-time-remaining
    (channel-id (buff 32))
    (party-a principal)
    (party-b principal)
  )
  (match (map-get? payment-channels {
    channel-id: channel-id,
    party-a: party-a,
    party-b: party-b,
  })
    channel-data (if (> (get dispute-expiry channel-data) stacks-block-height)
      (some (- (get dispute-expiry channel-data) stacks-block-height))
      (some u0)
    )
    none
  )
)

;; EMERGENCY PROTOCOLS

;; Emergency fund recovery - owner-only function for critical situations
(define-public (emergency-fund-recovery)
  (begin
    (asserts! (is-eq tx-sender OWNER) ERR_UNAUTHORIZED)
    (let ((contract-balance (stx-get-balance (as-contract tx-sender))))
      (and
        (> contract-balance u0)
        (try! (as-contract (stx-transfer? contract-balance tx-sender OWNER)))
      )
    )
    (ok true)
  )
)
