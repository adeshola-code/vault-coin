;; VaultCoin Protocol: Next-Generation Collateralized Stablecoin Infrastructure
;;
;; Title: VaultCoin - Bitcoin-Collateralized Synthetic USD Protocol
;;
;; Summary: 
;; Advanced DeFi lending protocol that transforms Bitcoin holdings into productive 
;; capital through over-collateralized synthetic USD positions. Engineered with 
;; enterprise-grade risk management, dynamic interest accrual, and autonomous 
;; liquidation mechanisms.
;;
;; Description:
;; VaultCoin represents a paradigm shift in Bitcoin utility within the DeFi ecosystem.
;; Users deposit Bitcoin as collateral to mint synthetic USD tokens, maintaining full
;; exposure to Bitcoin appreciation while accessing immediate liquidity. The protocol
;; employs sophisticated algorithmic risk assessment, real-time price oracles, and
;; automated position management to ensure system solvency and capital efficiency.

;; ERROR CODES & SYSTEM CONSTANTS

;; Protocol error definitions
(define-constant ERR-NOT-AUTHORIZED (err u1000))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u1001))
(define-constant ERR-POSITION-NOT-FOUND (err u1002))
(define-constant ERR-UNDERCOLLATERALIZED (err u1003))
(define-constant ERR-MINIMUM-LOAN-REQUIRED (err u1004))
(define-constant ERR-INSUFFICIENT-DEBT (err u1005))
(define-constant ERR-PRICE-EXPIRED (err u1006))
(define-constant ERR-PROTOCOL-PAUSED (err u1007))
(define-constant ERR-INVALID-AMOUNT (err u1008))
(define-constant ERR-NO-PRICE-DATA (err u1009))

;; Risk management parameters
(define-constant COLLATERAL-RATIO u150) ;; 150% minimum collateral ratio (1.5x)
(define-constant LIQUIDATION-THRESHOLD u120) ;; 120% liquidation threshold
(define-constant LIQUIDATION-PENALTY u10) ;; 10% liquidation penalty
(define-constant MINIMUM_LOAN_AMOUNT u100000000) ;; 100 synthetic USD (8 decimals)
(define-constant PRICE_EXPIRY u86400) ;; Price feed validity: 24 hours
(define-constant INTEREST_RATE_PER_BLOCK u5) ;; 0.0005% per block (~10% APR)
(define-constant INTEREST_RATE_DENOMINATOR u1000000) ;; Interest precision factor

;; PROTOCOL STATE MANAGEMENT

;; Administrative state variables
(define-data-var protocol-owner principal tx-sender)
(define-data-var protocol-paused bool false)

;; System financial metrics
(define-data-var total-debt uint u0) ;; Aggregate system debt
(define-data-var total-collateral uint u0) ;; Total BTC collateral locked
(define-data-var stability-fee uint u0) ;; Accumulated protocol fees
(define-data-var last-accrual-block uint stacks-block-height) ;; Interest tracking

;; Oracle price feed management
(define-data-var btc-price-in-usd (optional {
  price: uint,
  timestamp: uint,
}) none)
(define-data-var current-time uint u0) ;; Mock timestamp for testing

;; User position registry
(define-map positions
  principal
  {
    collateral: uint, ;; BTC collateral amount (satoshis)
    debt: uint, ;; Synthetic USD debt outstanding
    last-update-block: uint, ;; Last position modification block
  }
)

;; Synthetic USD token definition
(define-fungible-token vault-usd)

;; ADMINISTRATIVE & GOVERNANCE FUNCTIONS

;; Transfer protocol ownership to new address
(define-public (set-protocol-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (ok (var-set protocol-owner new-owner))
  )
)

;; Emergency protocol pause mechanism
(define-public (pause-protocol (paused bool))
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (ok (var-set protocol-paused paused))
  )
)

;; Oracle price feed update with validation
(define-public (update-btc-price
    (price uint)
    (timestamp uint)
  )
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (> price u0) ERR-INVALID-AMOUNT)
    (var-set btc-price-in-usd
      (some {
        price: price,
        timestamp: timestamp,
      })
    )
    (ok true)
  )
)

;; Development time manipulation for testing
(define-public (set-current-time (time uint))
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (ok (var-set current-time time))
  )
)

;; CORE FINANCIAL CALCULATIONS & UTILITIES

;; Calculate USD value of BTC collateral
(define-private (collateral-value
    (collateral-amount uint)
    (price uint)
  )
  (* collateral-amount price)
)

;; Determine minimum collateral required for debt amount
(define-private (required-collateral
    (debt-amount uint)
    (price uint)
  )
  (/ (* debt-amount COLLATERAL-RATIO) (/ price u100))
)

;; Assess position safety against liquidation threshold
(define-private (is-position-safe
    (user principal)
    (btc-price uint)
  )
  (let (
      (position (unwrap! (map-get? positions user) false))
      (debt (get debt position))
      (collateral (get collateral position))
      (collateral-value-usd (collateral-value collateral btc-price))
      (min-collateral-value-usd (/ (* debt COLLATERAL-RATIO) u100))
    )
    (>= collateral-value-usd min-collateral-value-usd)
  )
)

;; Compound interest calculation for given time period
(define-private (calculate-interest
    (debt uint)
    (blocks-passed uint)
  )
  (/ (* debt (* blocks-passed INTEREST_RATE_PER_BLOCK)) INTEREST_RATE_DENOMINATOR)
)

;; System-wide interest accrual processing
(define-private (accrue-global-interest)
  (let (
      (current-block stacks-block-height)
      (last-block (var-get last-accrual-block))
      (blocks-passed (- current-block last-block))
      (total-system-debt (var-get total-debt))
      (interest-accrued (calculate-interest total-system-debt blocks-passed))
    )
    (begin
      (if (> blocks-passed u0)
        (begin
          (var-set stability-fee (+ (var-get stability-fee) interest-accrued))
          (var-set total-debt (+ total-system-debt interest-accrued))
          (var-set last-accrual-block current-block)
        )
        false
      )
      true
    )
  )
)

;; Individual position interest accrual with state update
(define-private (accrue-position-interest (user principal))
  (let (
      (position (unwrap! (map-get? positions user) {
        debt: u0,
        collateral: u0,
        last-update-block: stacks-block-height,
      }))
      (debt (get debt position))
      (collateral (get collateral position))
      (last-update (get last-update-block position))
      (blocks-passed (- stacks-block-height last-update))
      (interest-accrued (calculate-interest debt blocks-passed))
      (new-debt (+ debt interest-accrued))
      (updated-position {
        collateral: collateral,
        debt: new-debt,
        last-update-block: stacks-block-height,
      })
    )
    (begin
      (if (> blocks-passed u0)
        (map-set positions user updated-position)
        false
      )
      updated-position
    )
  )
)

;; Oracle price retrieval with staleness validation
(define-read-only (get-current-price)
  (match (var-get btc-price-in-usd)
    price-data (let (
        (price (get price price-data))
        (timestamp (get timestamp price-data))
        (current-timestamp (var-get current-time))
      )
      (if (>= (- current-timestamp timestamp) PRICE_EXPIRY)
        ERR-PRICE-EXPIRED
        (if (<= price u0)
          ERR-PRICE-EXPIRED
          (ok price)
        )
      )
    )
    ERR-NO-PRICE-DATA
  )
)

;; CORE PROTOCOL FUNCTIONS - POSITION MANAGEMENT

;; Create new collateralized debt position or expand existing
(define-public (create-position
    (btc-amount uint)
    (stable-amount uint)
  )
  (begin
    (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
    (asserts! (>= btc-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= stable-amount MINIMUM_LOAN_AMOUNT) ERR-MINIMUM-LOAN-REQUIRED)
    ;; Retrieve current BTC price with error propagation
    (let (
        (btc-price (try! (get-current-price)))
        (user tx-sender)
        (existing-position (map-get? positions user))
      )
      (begin
        ;; Apply system-wide interest accrual
        (accrue-global-interest)
        ;; Handle existing position interest or initialize new position
        (let ((current-position (if (is-some existing-position)
            (accrue-position-interest user)
            {
              collateral: u0,
              debt: u0,
              last-update-block: stacks-block-height,
            }
          )))
          ;; Calculate post-transaction position metrics
          (let (
              (old-collateral (get collateral current-position))
              (old-debt (get debt current-position))
              (new-collateral (+ old-collateral btc-amount))
              (new-debt (+ old-debt stable-amount))
              (min-required-collateral (required-collateral new-debt btc-price))
            )
            (begin
              ;; Enforce collateralization requirements
              (asserts!
                (>= (collateral-value new-collateral btc-price)
                  min-required-collateral
                )
                ERR-INSUFFICIENT-COLLATERAL
              )
              ;; Update position registry
              (map-set positions user {
                collateral: new-collateral,
                debt: new-debt,
                last-update-block: stacks-block-height,
              })
              ;; Update system aggregates
              (var-set total-collateral (+ (var-get total-collateral) btc-amount))
              (var-set total-debt (+ (var-get total-debt) stable-amount))
              ;; Mint synthetic USD to user
              (ft-mint? vault-usd stable-amount user)
            )
          )
        )
      )
    )
  )
)

;; Deposit additional BTC collateral to strengthen position
(define-public (add-collateral (btc-amount uint))
  (let (
      (user tx-sender)
      (position (unwrap! (map-get? positions user) ERR-POSITION-NOT-FOUND))
    )
    (begin
      (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
      (asserts! (> btc-amount u0) ERR-INVALID-AMOUNT)
      ;; Apply global interest before position modification
      (accrue-global-interest)
      ;; Update position with accrued interest and new collateral
      (let (
          (updated-position (accrue-position-interest user))
          (new-debt (get debt updated-position))
          (current-collateral (get collateral updated-position))
          (new-collateral (+ current-collateral btc-amount))
        )
        (begin
          ;; Update position with enhanced collateral
          (map-set positions user {
            collateral: new-collateral,
            debt: new-debt,
            last-update-block: stacks-block-height,
          })
          ;; Update system totals
          (var-set total-collateral (+ (var-get total-collateral) btc-amount))
          (ok true)
        )
      )
    )
  )
)

;; Repay outstanding debt and potentially close position
(define-public (repay-debt (amount uint))
  (let (
      (user tx-sender)
      (position (unwrap! (map-get? positions user) ERR-POSITION-NOT-FOUND))
    )
    (begin
      (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
      (asserts! (> amount u0) ERR-INVALID-AMOUNT)
      ;; Apply global interest accrual
      (accrue-global-interest)
      ;; Process position with accumulated interest
      (let (
          (updated-position (accrue-position-interest user))
          (current-debt (get debt updated-position))
          (collateral (get collateral updated-position))
          (repay-amount (if (> amount current-debt)
            current-debt
            amount
          ))
          (new-debt (- current-debt repay-amount))
        )
        (begin
          (asserts! (<= repay-amount current-debt) ERR-INSUFFICIENT-DEBT)
          ;; Burn synthetic USD tokens from user
          (try! (ft-burn? vault-usd repay-amount user))
          ;; Handle position closure or debt reduction
          (if (is-eq new-debt u0)
            ;; Full repayment: return collateral and close position
            (begin
              (map-delete positions user)
              (var-set total-collateral (- (var-get total-collateral) collateral))
            )
            ;; Partial repayment: update position with reduced debt
            (map-set positions user {
              collateral: collateral,
              debt: new-debt,
              last-update-block: stacks-block-height,
            })
          )
          ;; Update system debt metrics
          (var-set total-debt (- (var-get total-debt) repay-amount))
          (ok true)
        )
      )
    )
  )
)

;; Withdraw BTC collateral while maintaining safety ratios
(define-public (withdraw-collateral (btc-amount uint))
  (begin
    (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
    (asserts! (> btc-amount u0) ERR-INVALID-AMOUNT)
    ;; Retrieve current BTC price for safety calculations
    (let (
        (btc-price (try! (get-current-price)))
        (user tx-sender)
      )
      (begin
        ;; Apply global interest accrual
        (accrue-global-interest)
        ;; Process position with interest and validate withdrawal
        (let (
            (updated-position (accrue-position-interest user))
            (current-debt (get debt updated-position))
            (current-collateral (get collateral updated-position))
            (new-collateral (- current-collateral btc-amount))
            (min-required-collateral (required-collateral current-debt btc-price))
          )
          (begin
            (asserts! (<= btc-amount current-collateral)
              ERR-INSUFFICIENT-COLLATERAL
            )
            (asserts!
              (>= (collateral-value new-collateral btc-price)
                min-required-collateral
              )
              ERR-UNDERCOLLATERALIZED
            )
            ;; Update position with reduced collateral
            (map-set positions user {
              collateral: new-collateral,
              debt: current-debt,
              last-update-block: stacks-block-height,
            })
            ;; Update system collateral total
            (var-set total-collateral (- (var-get total-collateral) btc-amount))
            (ok true)
          )
        )
      )
    )
  )
)

;; LIQUIDATION ENGINE

;; Execute liquidation of undercollateralized position
(define-public (liquidate-position (user principal))
  (begin
    (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
    (let (
        (position (unwrap! (map-get? positions user) ERR-POSITION-NOT-FOUND))
        (liquidator tx-sender)
      )
      (begin
        (asserts! (not (is-eq user liquidator)) ERR-NOT-AUTHORIZED)
        ;; Retrieve current BTC price for liquidation calculations
        (let ((btc-price (try! (get-current-price))))
          (begin
            ;; Apply global interest accrual
            (accrue-global-interest)
            ;; Process position with interest and validate liquidation eligibility
            (let (
                (updated-position (accrue-position-interest user))
                (debt (get debt updated-position))
                (collateral (get collateral updated-position))
                (collateral-value-usd (collateral-value collateral btc-price))
                (min-safety-value (/ (* debt LIQUIDATION-THRESHOLD) u100))
              )
              (begin
                ;; Verify position is eligible for liquidation
                (asserts! (< collateral-value-usd min-safety-value)
                  ERR-NOT-AUTHORIZED
                )
                ;; Liquidator must repay the full outstanding debt
                (try! (ft-burn? vault-usd debt liquidator))
                ;; Calculate liquidation economics
                (let (
                    (liquidation-bonus (/ (* collateral LIQUIDATION-PENALTY) u100))
                    (liquidator-collateral (- collateral liquidation-bonus))
                  )
                  (begin
                    ;; Update system aggregates
                    (var-set total-collateral
                      (- (var-get total-collateral) collateral)
                    )
                    (var-set total-debt (- (var-get total-debt) debt))
                    ;; Remove liquidated position from registry
                    (map-delete positions user)
                    ;; Allocate liquidation penalty to protocol treasury
                    (var-set stability-fee
                      (+ (var-get stability-fee) liquidation-bonus)
                    )
                    (ok true)
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; READ-ONLY INTERFACE & ANALYTICS

;; Retrieve user position details
(define-read-only (get-position (user principal))
  (map-get? positions user)
)

;; Calculate current collateralization ratio for position
(define-read-only (get-collateralization-ratio (user principal))
  (match (map-get? positions user)
    position (match (var-get btc-price-in-usd)
      price-data (let (
          (price (get price price-data))
          (collateral (get collateral position))
          (debt (get debt position))
        )
        (if (is-eq debt u0)
          none
          (some (/ (* (collateral-value collateral price) u100) debt))
        )
      )
      none
    )
    none
  )
)

;; Comprehensive protocol statistics and health metrics
(define-read-only (get-protocol-stats)
  {
    total-debt: (var-get total-debt),
    total-collateral: (var-get total-collateral),
    stability-fee: (var-get stability-fee),
    protocol-paused: (var-get protocol-paused),
    btc-price: (var-get btc-price-in-usd),
  }
)

;; PROTOCOL INITIALIZATION

;; Initialize contract ownership on deployment
(define-private (set-contract-owner)
  (var-set protocol-owner tx-sender)
)

;; Execute initialization
(set-contract-owner)
