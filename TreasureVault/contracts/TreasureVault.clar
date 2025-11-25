;; TreasureVault - Structured Asset Accumulation Protocol
;; A smart contract for disciplined wealth building with milestone rewards

;; Constants
(define-constant contract-admin tx-sender)
(define-constant err-admin-only (err u100))
(define-constant err-vault-not-found (err u101))
(define-constant err-vault-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-vault-frozen (err u105))
(define-constant err-unauthorized (err u106))

;; Data Variables
(define-data-var total-vaults-created uint u0)
(define-data-var withdrawal-fee-basis-points uint u100) ;; 1% = 100 basis points

;; Data Maps
(define-map treasure-vaults
  { holder: principal }
  {
    vault-label: (string-ascii 50),
    target-amount: uint,
    current-holdings: uint,
    scheduled-contribution: uint,
    contribution-interval-blocks: uint, ;; blocks between scheduled deposits
    last-contribution-block: uint,
    vault-creation-block: uint,
    vault-active: bool,
    auto-compound-rewards: bool
  }
)

(define-map holder-metrics
  { holder: principal }
  { 
    total-contributed: uint,
    total-withdrawn: uint,
    rewards-earned: uint
  }
)

(define-map transaction-log
  { holder: principal, transaction-id: uint }
  {
    transaction-amount: uint,
    block-height: uint,
    transaction-type: (string-ascii 20) ;; "deposit", "scheduled", "milestone"
  }
)

(define-map holder-transaction-count
  { holder: principal }
  { transaction-total: uint }
)

;; Read-only functions
(define-read-only (get-treasure-vault (holder principal))
  (map-get? treasure-vaults { holder: holder })
)

(define-read-only (get-holder-metrics (holder principal))
  (default-to 
    { total-contributed: u0, total-withdrawn: u0, rewards-earned: u0 }
    (map-get? holder-metrics { holder: holder })
  )
)

(define-read-only (get-transaction-record (holder principal) (transaction-id uint))
  (map-get? transaction-log { holder: holder, transaction-id: transaction-id })
)

(define-read-only (get-withdrawal-fee)
  (var-get withdrawal-fee-basis-points)
)

(define-read-only (calculate-progress (holder principal))
  (let (
    (vault (unwrap! (get-treasure-vault holder) (err err-vault-not-found)))
  )
    (ok {
      completion-percentage: (/ (* (get current-holdings vault) u10000) (get target-amount vault)),
      remaining-balance: (- (get target-amount vault) (get current-holdings vault))
    })
  )
)

(define-read-only (get-transaction-count (holder principal))
  (default-to 
    { transaction-total: u0 }
    (map-get? holder-transaction-count { holder: holder })
  )
)

(define-read-only (get-current-block-height)
  stacks-block-height
)

;; Public functions
(define-public (create-treasure-vault 
  (vault-label (string-ascii 50))
  (target-amount uint)
  (scheduled-contribution uint)
  (contribution-interval-blocks uint)
  (auto-compound-rewards bool)
)
  (let (
    (existing-vault (get-treasure-vault tx-sender))
    (creation-block stacks-block-height)
  )
    (asserts! (is-none existing-vault) err-vault-exists)
    (asserts! (> target-amount u0) err-invalid-input)
    
    (map-set treasure-vaults
      { holder: tx-sender }
      {
        vault-label: vault-label,
        target-amount: target-amount,
        current-holdings: u0,
        scheduled-contribution: scheduled-contribution,
        contribution-interval-blocks: contribution-interval-blocks,
        last-contribution-block: creation-block,
        vault-creation-block: creation-block,
        vault-active: true,
        auto-compound-rewards: auto-compound-rewards
      }
    )
    
    (var-set total-vaults-created (+ (var-get total-vaults-created) u1))
    (ok true)
  )
)

(define-public (deposit-to-vault (deposit-amount uint))
  (let (
    (vault (unwrap! (get-treasure-vault tx-sender) err-vault-not-found))
    (metrics (get-holder-metrics tx-sender))
    (tx-id (get transaction-total (get-transaction-count tx-sender)))
    (current-block stacks-block-height)
  )
    (asserts! (> deposit-amount u0) err-invalid-input)
    (asserts! (get vault-active vault) err-vault-frozen)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    
    ;; Update treasure vault
    (map-set treasure-vaults
      { holder: tx-sender }
      (merge vault {
        current-holdings: (+ (get current-holdings vault) deposit-amount),
        last-contribution-block: current-block
      })
    )
    
    ;; Update holder metrics
    (map-set holder-metrics
      { holder: tx-sender }
      (merge metrics {
        total-contributed: (+ (get total-contributed metrics) deposit-amount)
      })
    )
    
    ;; Record transaction in log
    (map-set transaction-log
      { holder: tx-sender, transaction-id: tx-id }
      {
        transaction-amount: deposit-amount,
        block-height: current-block,
        transaction-type: "deposit"
      }
    )
    
    ;; Increment transaction counter
    (map-set holder-transaction-count
      { holder: tx-sender }
      { transaction-total: (+ tx-id u1) }
    )
    
    (ok true)
  )
)

(define-public (withdraw-from-vault (withdrawal-amount uint))
  (let (
    (vault (unwrap! (get-treasure-vault tx-sender) err-vault-not-found))
    (metrics (get-holder-metrics tx-sender))
    (fee-amount (/ (* withdrawal-amount (var-get withdrawal-fee-basis-points)) u10000))
    (net-withdrawal (- withdrawal-amount fee-amount))
  )
    (asserts! (> withdrawal-amount u0) err-invalid-input)
    (asserts! (>= (get current-holdings vault) withdrawal-amount) err-insufficient-funds)
    
    ;; Transfer STX from contract to holder (minus fee)
    (try! (as-contract (stx-transfer? net-withdrawal tx-sender tx-sender)))
    
    ;; Update treasure vault
    (map-set treasure-vaults
      { holder: tx-sender }
      (merge vault {
        current-holdings: (- (get current-holdings vault) withdrawal-amount)
      })
    )
    
    ;; Update holder metrics
    (map-set holder-metrics
      { holder: tx-sender }
      (merge metrics {
        total-withdrawn: (+ (get total-withdrawn metrics) withdrawal-amount)
      })
    )
    
    (ok net-withdrawal)
  )
)

(define-public (update-target-amount (new-target uint))
  (let (
    (vault (unwrap! (get-treasure-vault tx-sender) err-vault-not-found))
  )
    (asserts! (> new-target u0) err-invalid-input)
    
    (map-set treasure-vaults
      { holder: tx-sender }
      (merge vault { target-amount: new-target })
    )
    (ok true)
  )
)

(define-public (toggle-vault-status)
  (let (
    (vault (unwrap! (get-treasure-vault tx-sender) err-vault-not-found))
  )
    (map-set treasure-vaults
      { holder: tx-sender }
      (merge vault { vault-active: (not (get vault-active vault)) })
    )
    (ok (not (get vault-active vault)))
  )
)

(define-public (award-milestone-reward (recipient principal) (reward-amount uint))
  (let (
    (vault (unwrap! (get-treasure-vault recipient) err-vault-not-found))
    (metrics (get-holder-metrics recipient))
    (tx-id (get transaction-total (get-transaction-count recipient)))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (asserts! (> reward-amount u0) err-invalid-input)
    
    ;; Update treasure vault
    (map-set treasure-vaults
      { holder: recipient }
      (merge vault {
        current-holdings: (+ (get current-holdings vault) reward-amount)
      })
    )
    
    ;; Update holder metrics with rewards
    (map-set holder-metrics
      { holder: recipient }
      (merge metrics {
        rewards-earned: (+ (get rewards-earned metrics) reward-amount)
      })
    )
    
    ;; Record as milestone reward
    (map-set transaction-log
      { holder: recipient, transaction-id: tx-id }
      {
        transaction-amount: reward-amount,
        block-height: current-block,
        transaction-type: "milestone"
      }
    )
    
    (map-set holder-transaction-count
      { holder: recipient }
      { transaction-total: (+ tx-id u1) }
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (adjust-withdrawal-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (asserts! (<= new-fee u1000) err-invalid-input) ;; Max 10%
    (var-set withdrawal-fee-basis-points new-fee)
    (ok true)
  )
)