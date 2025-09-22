
;; title: InheritancePool
;; version: 1.0.0
;; summary: Cross-chain AMM liquidity pool for Bitcoin inheritance planning on Stacks
;; description: A smart contract that enables users to create inheritance pools,
;;              deposit Bitcoin/STX, and manage cross-chain liquidity for inheritance planning

;; traits
;;

;; token definitions
;;

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-pool-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-pool-locked (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-beneficiary-not-found (err u106))
(define-constant err-inheritance-not-due (err u107))
(define-constant err-pool-already-exists (err u108))

;; Pool status constants
(define-constant pool-active u1)
(define-constant pool-locked u2)
(define-constant pool-inherited u3)

;; Minimum amounts
(define-constant min-deposit-amount u1000000) ;; 1 STX in microSTX
(define-constant min-inheritance-delay u144) ;; ~1 day in blocks

;; data vars
(define-data-var next-pool-id uint u1)
(define-data-var contract-paused bool false)
(define-data-var total-pools uint u0)
(define-data-var total-liquidity uint u0)

;; data maps

;; Main inheritance pool data structure
(define-map inheritance-pools
  uint ;; pool-id
  {
    owner: principal,
    beneficiaries: (list 10 principal),
    stx-balance: uint,
    btc-balance: uint, ;; tracked in satoshis
    status: uint,
    created-at: uint,
    inheritance-delay: uint, ;; blocks until inheritance can be claimed
    last-activity: uint, ;; last block of owner activity
    pool-name: (string-ascii 64)
  }
)

;; Beneficiary shares mapping
(define-map beneficiary-shares
  { pool-id: uint, beneficiary: principal }
  { share-percentage: uint } ;; percentage * 100 (e.g., 2500 = 25%)
)

;; Pool ownership verification
(define-map pool-owners
  principal
  (list 50 uint) ;; list of pool IDs owned by principal
)

;; Activity tracking for inheritance delay
(define-map owner-activity
  { pool-id: uint }
  { last-heartbeat: uint, heartbeat-frequency: uint }
)

;; Liquidity provider data for AMM functionality
(define-map liquidity-providers
  { pool-id: uint, provider: principal }
  { stx-provided: uint, btc-provided: uint, lp-tokens: uint }
)

;; AMM pool reserves for cross-chain swaps
(define-map amm-reserves
  uint ;; pool-id
  { stx-reserve: uint, btc-reserve: uint, total-lp-tokens: uint }
)

;; public functions

;; Create a new inheritance pool
(define-public (create-inheritance-pool
  (pool-name (string-ascii 64))
  (beneficiaries (list 10 principal))
  (shares (list 10 uint)) ;; corresponding share percentages
  (inheritance-delay uint))
  (let (
    (pool-id (var-get next-pool-id))
    (current-block block-height)
  )
    ;; Validate inputs
    (asserts! (> inheritance-delay min-inheritance-delay) err-invalid-amount)
    (asserts! (is-eq (len beneficiaries) (len shares)) err-invalid-amount)
    (asserts! (is-eq (fold + shares u0) u10000) err-invalid-amount) ;; shares must sum to 100%

    ;; Create the pool
    (map-set inheritance-pools pool-id {
      owner: tx-sender,
      beneficiaries: beneficiaries,
      stx-balance: u0,
      btc-balance: u0,
      status: pool-active,
      created-at: current-block,
      inheritance-delay: inheritance-delay,
      last-activity: current-block,
      pool-name: pool-name
    })

    ;; Set beneficiary shares
    (map set-beneficiary-share
         (map make-beneficiary-key beneficiaries (list pool-id pool-id pool-id pool-id pool-id pool-id pool-id pool-id pool-id pool-id))
         shares)

    ;; Initialize AMM reserves
    (map-set amm-reserves pool-id {
      stx-reserve: u0,
      btc-reserve: u0,
      total-lp-tokens: u0
    })

    ;; Update owner's pool list
    (map-set pool-owners tx-sender
      (unwrap-panic (as-max-len?
        (append (default-to (list) (map-get? pool-owners tx-sender)) pool-id)
        u50)))

    ;; Initialize activity tracking
    (map-set owner-activity { pool-id: pool-id } {
      last-heartbeat: current-block,
      heartbeat-frequency: inheritance-delay
    })

    ;; Update contract state
    (var-set next-pool-id (+ pool-id u1))
    (var-set total-pools (+ (var-get total-pools) u1))

    (ok pool-id)
  )
)

;; Deposit STX into an inheritance pool
(define-public (deposit-stx (pool-id uint) (amount uint))
  (let (
    (pool (unwrap! (map-get? inheritance-pools pool-id) err-pool-not-found))
    (current-block block-height)
  )
    ;; Validate deposit
    (asserts! (>= amount min-deposit-amount) err-invalid-amount)
    (asserts! (is-eq (get status pool) pool-active) err-pool-locked)
    (asserts! (is-eq (get owner pool) tx-sender) err-unauthorized)

    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update pool balance
    (map-set inheritance-pools pool-id
      (merge pool {
        stx-balance: (+ (get stx-balance pool) amount),
        last-activity: current-block
      }))

    ;; Update activity tracking
    (map-set owner-activity { pool-id: pool-id } {
      last-heartbeat: current-block,
      heartbeat-frequency: (get inheritance-delay pool)
    })

    ;; Update total liquidity
    (var-set total-liquidity (+ (var-get total-liquidity) amount))

    (ok amount)
  )
)

;; Owner heartbeat to prevent premature inheritance
(define-public (owner-heartbeat (pool-id uint))
  (let (
    (pool (unwrap! (map-get? inheritance-pools pool-id) err-pool-not-found))
    (current-block block-height)
  )
    ;; Validate ownership
    (asserts! (is-eq (get owner pool) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status pool) pool-active) err-pool-locked)

    ;; Update activity
    (map-set inheritance-pools pool-id
      (merge pool { last-activity: current-block }))

    (map-set owner-activity { pool-id: pool-id } {
      last-heartbeat: current-block,
      heartbeat-frequency: (get inheritance-delay pool)
    })

    (ok true)
  )
)

;; Withdraw funds (owner only, before inheritance)
(define-public (withdraw-stx (pool-id uint) (amount uint))
  (let (
    (pool (unwrap! (map-get? inheritance-pools pool-id) err-pool-not-found))
    (current-block block-height)
  )
    ;; Validate withdrawal
    (asserts! (is-eq (get owner pool) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status pool) pool-active) err-pool-locked)
    (asserts! (<= amount (get stx-balance pool)) err-insufficient-balance)

    ;; Transfer STX back to owner
    (try! (as-contract (stx-transfer? amount tx-sender (get owner pool))))

    ;; Update pool balance
    (map-set inheritance-pools pool-id
      (merge pool {
        stx-balance: (- (get stx-balance pool) amount),
        last-activity: current-block
      }))

    ;; Update activity tracking
    (map-set owner-activity { pool-id: pool-id } {
      last-heartbeat: current-block,
      heartbeat-frequency: (get inheritance-delay pool)
    })

    ;; Update total liquidity
    (var-set total-liquidity (- (var-get total-liquidity) amount))

    (ok amount)
  )
)

;; Claim inheritance (beneficiaries only, after delay)
(define-public (claim-inheritance (pool-id uint))
  (let (
    (pool (unwrap! (map-get? inheritance-pools pool-id) err-pool-not-found))
    (current-block block-height)
    (beneficiary-share (unwrap! (map-get? beneficiary-shares { pool-id: pool-id, beneficiary: tx-sender }) err-beneficiary-not-found))
    (inheritance-due-block (+ (get last-activity pool) (get inheritance-delay pool)))
  )
    ;; Validate inheritance claim
    (asserts! (is-eq (get status pool) pool-active) err-pool-locked)
    (asserts! (>= current-block inheritance-due-block) err-inheritance-not-due)

    ;; Calculate beneficiary's share
    (let (
      (total-stx (get stx-balance pool))
      (beneficiary-amount (/ (* total-stx (get share-percentage beneficiary-share)) u10000))
    )
      ;; Transfer inheritance to beneficiary
      (try! (as-contract (stx-transfer? beneficiary-amount tx-sender tx-sender)))

      ;; Update pool - mark as inherited if fully claimed
      (let ((remaining-balance (- total-stx beneficiary-amount)))
        (map-set inheritance-pools pool-id
          (merge pool {
            stx-balance: remaining-balance,
            status: (if (is-eq remaining-balance u0) pool-inherited pool-active)
          }))

        ;; Update total liquidity
        (var-set total-liquidity (- (var-get total-liquidity) beneficiary-amount))

        (ok beneficiary-amount)
      )
    )
  )
)

;; Emergency pause (owner only)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Resume contract (owner only)
(define-public (resume-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; read only functions

;; Get pool information
(define-read-only (get-pool-info (pool-id uint))
  (map-get? inheritance-pools pool-id)
)

;; Get beneficiary share
(define-read-only (get-beneficiary-share (pool-id uint) (beneficiary principal))
  (map-get? beneficiary-shares { pool-id: pool-id, beneficiary: beneficiary })
)

;; Check if inheritance is claimable
(define-read-only (is-inheritance-claimable (pool-id uint))
  (match (map-get? inheritance-pools pool-id)
    pool (>= block-height (+ (get last-activity pool) (get inheritance-delay pool)))
    false
  )
)

;; Get owner's pool list
(define-read-only (get-owner-pools (owner principal))
  (default-to (list) (map-get? pool-owners owner))
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-pools: (var-get total-pools),
    total-liquidity: (var-get total-liquidity),
    contract-paused: (var-get contract-paused)
  }
)

;; Get AMM pool reserves
(define-read-only (get-amm-reserves (pool-id uint))
  (map-get? amm-reserves pool-id)
)

;; Calculate inheritance amount for beneficiary
(define-read-only (calculate-inheritance-amount (pool-id uint) (beneficiary principal))
  (match (map-get? inheritance-pools pool-id)
    pool (match (map-get? beneficiary-shares { pool-id: pool-id, beneficiary: beneficiary })
      share (ok (/ (* (get stx-balance pool) (get share-percentage share)) u10000))
      err-beneficiary-not-found
    )
    err-pool-not-found
  )
)

;; private functions

;; Helper function to create beneficiary-share key
(define-private (make-beneficiary-key (beneficiary principal) (pool-id uint))
  { pool-id: pool-id, beneficiary: beneficiary }
)

;; Helper function to set beneficiary share
(define-private (set-beneficiary-share (key { pool-id: uint, beneficiary: principal }) (share uint))
  (map-set beneficiary-shares key { share-percentage: share })
)

;; Validate beneficiary list and shares
(define-private (validate-beneficiaries (beneficiaries (list 10 principal)) (shares (list 10 uint)))
  (and
    (is-eq (len beneficiaries) (len shares))
    (is-eq (fold + shares u0) u10000) ;; Total shares must equal 100%
  )
)
