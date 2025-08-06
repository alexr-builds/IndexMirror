;; title: IndexMirror
;; version: 1.0.0
;; summary: Track major indices like S&P 500, NASDAQ, and create synthetic exposure to traditional assets
;; description: A smart contract that allows users to create synthetic positions in major stock indices
;;              by tracking their prices and enabling collateralized synthetic exposure.

;; traits
;;

;; token definitions
;; SIP-010 fungible token for synthetic index shares
(define-fungible-token synthetic-shares)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-INDEX-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u104))
(define-constant ERR-POSITION-NOT-FOUND (err u105))
(define-constant ERR-LIQUIDATION-THRESHOLD (err u106))
(define-constant ERR-UNAUTHORIZED (err u107))

;; Minimum collateral ratio (150%)
(define-constant MIN-COLLATERAL-RATIO u150)
;; Liquidation threshold (130%)
(define-constant LIQUIDATION-THRESHOLD u130)
;; Base unit for calculations (100 for percentage)
(define-constant PRECISION u100)

;; data vars
(define-data-var contract-active bool true)
(define-data-var total-positions uint u0)

;; data maps
;; Track major indices with their current prices (in micro-units)
(define-map indices 
  { index-name: (string-ascii 10) }
  { 
    price: uint,           ;; Current price in micro-units
    last-updated: uint,    ;; Block height of last update
    active: bool           ;; Whether the index is active for trading
  }
)

;; Track user positions in synthetic indices
(define-map positions
  { user: principal, position-id: uint }
  {
    index-name: (string-ascii 10),
    collateral-amount: uint,    ;; STX collateral deposited
    synthetic-amount: uint,     ;; Amount of synthetic shares
    entry-price: uint,          ;; Price when position was opened
    created-at: uint            ;; Block height when created
  }
)

;; Track user's position count
(define-map user-position-count principal uint)

;; Track total collateral deposited
(define-map total-collateral (string-ascii 10) uint)

;; Oracle addresses authorized to update prices
(define-map oracle-addresses principal bool)

;; public functions

;; Initialize the contract with major indices
(define-public (initialize-indices)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    ;; Initialize S&P 500 (starting price: $4,500 * 1000000 = 4,500,000,000 micro-units)
    (map-set indices 
      { index-name: "SPX" }
      { price: u4500000000, last-updated: block-height, active: true }
    )
    ;; Initialize NASDAQ (starting price: $15,000 * 1000000 = 15,000,000,000 micro-units)
    (map-set indices 
      { index-name: "NASDAQ" }
      { price: u15000000000, last-updated: block-height, active: true }
    )
    ;; Initialize Dow Jones (starting price: $35,000 * 1000000 = 35,000,000,000 micro-units)
    (map-set indices 
      { index-name: "DOW" }
      { price: u35000000000, last-updated: block-height, active: true }
    )
    (ok true)
  )
)

;; Add or update oracle address (only owner)
(define-public (set-oracle (oracle principal) (authorized bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set oracle-addresses oracle authorized)
    (ok true)
  )
)

;; Update index price (only authorized oracles)
(define-public (update-index-price (index-name (string-ascii 10)) (new-price uint))
  (begin
    (asserts! (default-to false (map-get? oracle-addresses tx-sender)) ERR-UNAUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
    
    (match (map-get? indices { index-name: index-name })
      index-data
      (begin
        (map-set indices 
          { index-name: index-name }
          (merge index-data { price: new-price, last-updated: block-height })
        )
        (ok true)
      )
      ERR-INDEX-NOT-FOUND
    )
  )
)

;; Open a synthetic position with STX collateral
(define-public (open-position (index-name (string-ascii 10)) (collateral-amount uint))
  (let (
    (user tx-sender)
    (user-pos-count (default-to u0 (map-get? user-position-count user)))
    (position-id (+ user-pos-count u1))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (> collateral-amount u0) ERR-INVALID-AMOUNT)
    
    (match (map-get? indices { index-name: index-name })
      index-data
      (let (
        (current-price (get price index-data))
        ;; Calculate synthetic amount: (collateral * precision) / (current-price * min-ratio / 100)
        (max-synthetic (/ (* collateral-amount PRECISION u100) (* current-price MIN-COLLATERAL-RATIO)))
      )
        (asserts! (get active index-data) ERR-INDEX-NOT-FOUND)
        (asserts! (> max-synthetic u0) ERR-INSUFFICIENT-COLLATERAL)
        
        ;; Transfer STX collateral from user
        (try! (stx-transfer? collateral-amount user (as-contract tx-sender)))
        
        ;; Mint synthetic shares to user
        (try! (ft-mint? synthetic-shares max-synthetic user))
        
        ;; Record the position
        (map-set positions
          { user: user, position-id: position-id }
          {
            index-name: index-name,
            collateral-amount: collateral-amount,
            synthetic-amount: max-synthetic,
            entry-price: current-price,
            created-at: block-height
          }
        )
        
        ;; Update counters
        (map-set user-position-count user position-id)
        (var-set total-positions (+ (var-get total-positions) u1))
        
        ;; Update total collateral for this index
        (map-set total-collateral 
          index-name 
          (+ (default-to u0 (map-get? total-collateral index-name)) collateral-amount)
        )
        
        (ok { position-id: position-id, synthetic-amount: max-synthetic })
      )
      ERR-INDEX-NOT-FOUND
    )
  )
)

;; Close a synthetic position
(define-public (close-position (position-id uint))
  (let (
    (user tx-sender)
    (position-key { user: user, position-id: position-id })
  )
    (match (map-get? positions position-key)
      position-data
      (let (
        (index-name (get index-name position-data))
        (collateral-amount (get collateral-amount position-data))
        (synthetic-amount (get synthetic-amount position-data))
        (entry-price (get entry-price position-data))
      )
        (match (map-get? indices { index-name: index-name })
          index-data
          (let (
            (current-price (get price index-data))
            ;; Calculate PnL: (current-price - entry-price) * synthetic-amount / precision
            (price-diff (if (>= current-price entry-price) 
                         (- current-price entry-price) 
                         (- entry-price current-price)))
            (pnl (/ (* price-diff synthetic-amount) u1000000)) ;; Adjust for micro-units
            (is-profit (>= current-price entry-price))
            (return-amount (if is-profit
                            (+ collateral-amount pnl)
                            (if (>= collateral-amount pnl) 
                              (- collateral-amount pnl) 
                              u0)))
          )
            ;; Burn synthetic shares
            (try! (ft-burn? synthetic-shares synthetic-amount user))
            
            ;; Return collateral (adjusted for PnL)
            (if (> return-amount u0)
              (try! (as-contract (stx-transfer? return-amount tx-sender user)))
              true
            )
            
            ;; Remove position
            (map-delete positions position-key)
            
            ;; Update total collateral
            (map-set total-collateral 
              index-name 
              (if (>= (default-to u0 (map-get? total-collateral index-name)) collateral-amount)
                (- (default-to u0 (map-get? total-collateral index-name)) collateral-amount)
                u0)
            )
            
            (ok { return-amount: return-amount, pnl: pnl, is-profit: is-profit })
          )
          ERR-INDEX-NOT-FOUND
        )
      )
      ERR-POSITION-NOT-FOUND
    )
  )
)

;; Emergency function to pause the contract (owner only)
(define-public (toggle-contract-active)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; read only functions

;; Get index information
(define-read-only (get-index-info (index-name (string-ascii 10)))
  (map-get? indices { index-name: index-name })
)

;; Get user position
(define-read-only (get-position (user principal) (position-id uint))
  (map-get? positions { user: user, position-id: position-id })
)

;; Get user's total position count
(define-read-only (get-user-position-count (user principal))
  (default-to u0 (map-get? user-position-count user))
)

;; Calculate current collateral ratio for a position
(define-read-only (get-position-health (user principal) (position-id uint))
  (match (map-get? positions { user: user, position-id: position-id })
    position-data
    (let (
      (index-name (get index-name position-data))
      (collateral-amount (get collateral-amount position-data))
      (synthetic-amount (get synthetic-amount position-data))
    )
      (match (map-get? indices { index-name: index-name })
        index-data
        (let (
          (current-price (get price index-data))
          (position-value (* synthetic-amount current-price))
          (collateral-ratio (/ (* collateral-amount u100 u1000000) position-value))
        )
          (ok {
            collateral-ratio: collateral-ratio,
            is-healthy: (>= collateral-ratio LIQUIDATION-THRESHOLD),
            liquidation-risk: (< collateral-ratio (+ LIQUIDATION-THRESHOLD u20))
          })
        )
        ERR-INDEX-NOT-FOUND
      )
    )
    ERR-POSITION-NOT-FOUND
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-positions: (var-get total-positions),
    contract-active: (var-get contract-active),
    spx-collateral: (default-to u0 (map-get? total-collateral "SPX")),
    nasdaq-collateral: (default-to u0 (map-get? total-collateral "NASDAQ")),
    dow-collateral: (default-to u0 (map-get? total-collateral "DOW"))
  })
)

;; Check if address is authorized oracle
(define-read-only (is-oracle (address principal))
  (default-to false (map-get? oracle-addresses address))
)

;; private functions

;; Calculate synthetic token amount based on collateral and current price
(define-private (calculate-synthetic-amount (collateral uint) (price uint) (ratio uint))
  (/ (* collateral PRECISION u100) (* price ratio))
)