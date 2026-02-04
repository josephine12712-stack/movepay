;; MovePay - Local Transport Payments System
;; A blockchain-based fare management system for local transportation networks

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INSUFFICIENT_BALANCE (err u402))
(define-constant ERR_USER_NOT_FOUND (err u404))
(define-constant ERR_ROUTE_NOT_FOUND (err u405))
(define-constant ERR_INVALID_AMOUNT (err u406))
(define-constant ERR_USER_ALREADY_EXISTS (err u407))
(define-constant ERR_ROUTE_ALREADY_EXISTS (err u408))
(define-constant ERR_INVALID_ROUTE_DATA (err u409))
(define-constant ERR_PAYMENT_FAILED (err u410))
(define-constant MIN_TOP_UP_AMOUNT u1000000) ;; 1 STX minimum top-up
(define-constant MAX_FARE_AMOUNT u50000000) ;; 50 STX maximum fare
(define-constant SYSTEM_FEE_RATE u100) ;; 1% system fee (100 basis points)

;; Data Variables
(define-data-var next-payment-id uint u1)
(define-data-var next-route-id uint u1)
(define-data-var system-fee-collector principal CONTRACT_OWNER)
(define-data-var total-payments-processed uint u0)
(define-data-var total-revenue uint u0)
(define-data-var emergency-stop bool false)

;; Data Maps

;; User account information
(define-map users
  principal
  {
    balance: uint,
    is-registered: bool,
    registration-block: uint,
    total-payments: uint,
    total-spent: uint,
    last-payment-block: uint
  }
)

;; Transport routes with fare information
(define-map routes
  uint ;; route-id
  {
    name: (string-ascii 50),
    base-fare: uint,
    distance-multiplier: uint, ;; fare per km in micro-STX
    is-active: bool,
    created-block: uint,
    total-trips: uint,
    total-revenue: uint
  }
)

;; Payment records
(define-map payments
  uint ;; payment-id
  {
    user: principal,
    route-id: uint,
    amount: uint,
    system-fee: uint,
    distance: uint,
    timestamp: uint,
    block-height: uint,
    payment-method: (string-ascii 20)
  }
)

;; User payment history (maps user to list of payment IDs)
(define-map user-payment-history
  principal
  (list 200 uint)
)

;; Route statistics
(define-map route-daily-stats
  { route-id: uint, date: uint }
  {
    trips: uint,
    revenue: uint,
    unique-users: uint
  }
)

;; Administrative functions

;; Initialize a new transport route
(define-public (add-route (name (string-ascii 50)) (base-fare uint) (distance-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> base-fare u0) ERR_INVALID_ROUTE_DATA)
    (asserts! (<= base-fare MAX_FARE_AMOUNT) ERR_INVALID_ROUTE_DATA)
    (asserts! (> (len name) u0) ERR_INVALID_ROUTE_DATA)
    
    (let ((route-id (var-get next-route-id)))
      (asserts! (is-none (map-get? routes route-id)) ERR_ROUTE_ALREADY_EXISTS)
      
      (map-set routes route-id {
        name: name,
        base-fare: base-fare,
        distance-multiplier: distance-multiplier,
        is-active: true,
        created-block: stacks-block-height,
        total-trips: u0,
        total-revenue: u0
      })
      
      (var-set next-route-id (+ route-id u1))
      (ok route-id)
    )
  )
)

;; Update route fare structure
(define-public (update-route-fare (route-id uint) (new-base-fare uint) (new-distance-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> new-base-fare u0) ERR_INVALID_AMOUNT)
    (asserts! (<= new-base-fare MAX_FARE_AMOUNT) ERR_INVALID_AMOUNT)
    
    (match (map-get? routes route-id)
      route-data (begin
        (map-set routes route-id (merge route-data {
          base-fare: new-base-fare,
          distance-multiplier: new-distance-multiplier
        }))
        (ok true)
      )
      ERR_ROUTE_NOT_FOUND
    )
  )
)

;; Toggle route active status
(define-public (toggle-route-status (route-id uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (match (map-get? routes route-id)
      route-data (begin
        (map-set routes route-id (merge route-data {
          is-active: (not (get is-active route-data))
        }))
        (ok (not (get is-active route-data)))
      )
      ERR_ROUTE_NOT_FOUND
    )
  )
)

;; Emergency stop function
(define-public (emergency-stop-toggle)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set emergency-stop (not (var-get emergency-stop)))
    (ok (var-get emergency-stop))
  )
)

;; User Management Functions

;; Register a new user in the transport system
(define-public (register-user)
  (begin
    (asserts! (not (var-get emergency-stop)) ERR_UNAUTHORIZED)
    
    (match (map-get? users tx-sender)
      existing-user ERR_USER_ALREADY_EXISTS
      (begin
        (map-set users tx-sender {
          balance: u0,
          is-registered: true,
          registration-block: stacks-block-height,
          total-payments: u0,
          total-spent: u0,
          last-payment-block: u0
        })
        (ok true)
      )
    )
  )
)

;; Top up user account balance
(define-public (top-up-balance (amount uint))
  (begin
    (asserts! (not (var-get emergency-stop)) ERR_UNAUTHORIZED)
    (asserts! (>= amount MIN_TOP_UP_AMOUNT) ERR_INVALID_AMOUNT)
    
    (match (map-get? users tx-sender)
      user-data (begin
        ;; Transfer STX from user to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update user balance
        (map-set users tx-sender (merge user-data {
          balance: (+ (get balance user-data) amount)
        }))
        
        (ok (+ (get balance user-data) amount))
      )
      ERR_USER_NOT_FOUND
    )
  )
)

;; Payment Processing Functions

;; Calculate fare based on route and distance
(define-private (calculate-fare (route-id uint) (distance uint))
  (match (map-get? routes route-id)
    route-data 
      (let (
        (base-fare (get base-fare route-data))
        (distance-cost (* distance (get distance-multiplier route-data)))
        (total-fare (+ base-fare distance-cost))
      )
        (ok total-fare)
      )
    ERR_ROUTE_NOT_FOUND
  )
)

;; Process transport fare payment
(define-public (pay-fare (route-id uint) (distance uint))
  (begin
    (asserts! (not (var-get emergency-stop)) ERR_UNAUTHORIZED)
    (asserts! (> distance u0) ERR_INVALID_AMOUNT)
    
    (let (
      (payment-id (var-get next-payment-id))
      (fare-calculation (try! (calculate-fare route-id distance)))
      (system-fee (/ (* fare-calculation SYSTEM_FEE_RATE) u10000))
      (total-amount (+ fare-calculation system-fee))
    )
      ;; Validate route is active
      (let ((route-data (unwrap! (map-get? routes route-id) ERR_ROUTE_NOT_FOUND)))
        (asserts! (get is-active route-data) ERR_ROUTE_NOT_FOUND)
      )
      
      ;; Process user payment
      (match (map-get? users tx-sender)
        user-data (begin
          (asserts! (get is-registered user-data) ERR_USER_NOT_FOUND)
          (asserts! (>= (get balance user-data) total-amount) ERR_INSUFFICIENT_BALANCE)
          
          ;; Update user account
          (map-set users tx-sender (merge user-data {
            balance: (- (get balance user-data) total-amount),
            total-payments: (+ (get total-payments user-data) u1),
            total-spent: (+ (get total-spent user-data) total-amount),
            last-payment-block: stacks-block-height
          }))
          
          ;; Record payment
          (map-set payments payment-id {
            user: tx-sender,
            route-id: route-id,
            amount: fare-calculation,
            system-fee: system-fee,
            distance: distance,
            timestamp: (unwrap-panic (get-stacks-block-info? time stacks-block-height)),
            block-height: stacks-block-height,
            payment-method: "balance"
          })
          
          ;; Update user payment history
          (let ((current-history (default-to (list) (map-get? user-payment-history tx-sender))))
            (map-set user-payment-history tx-sender 
              (unwrap-panic (as-max-len? (append current-history payment-id) u200))
            )
          )
          
          ;; Update route statistics
          (match (map-get? routes route-id)
            route-info (map-set routes route-id (merge route-info {
              total-trips: (+ (get total-trips route-info) u1),
              total-revenue: (+ (get total-revenue route-info) fare-calculation)
            }))
            false ;; This shouldn't happen as we checked above
          )
          
          ;; Update system statistics
          (var-set next-payment-id (+ payment-id u1))
          (var-set total-payments-processed (+ (var-get total-payments-processed) u1))
          (var-set total-revenue (+ (var-get total-revenue) fare-calculation))
          
          ;; Transfer system fee to fee collector
          (try! (as-contract (stx-transfer? system-fee tx-sender (var-get system-fee-collector))))
          
          (ok payment-id)
        )
        ERR_USER_NOT_FOUND
      )
    )
  )
)

;; Direct STX payment for fare (alternative to balance payment)
(define-public (pay-fare-direct (route-id uint) (distance uint))
  (begin
    (asserts! (not (var-get emergency-stop)) ERR_UNAUTHORIZED)
    (asserts! (> distance u0) ERR_INVALID_AMOUNT)
    
    (let (
      (payment-id (var-get next-payment-id))
      (fare-calculation (try! (calculate-fare route-id distance)))
      (system-fee (/ (* fare-calculation SYSTEM_FEE_RATE) u10000))
      (total-amount (+ fare-calculation system-fee))
    )
      ;; Validate route is active
      (let ((route-data (unwrap! (map-get? routes route-id) ERR_ROUTE_NOT_FOUND)))
        (asserts! (get is-active route-data) ERR_ROUTE_NOT_FOUND)
      )
      
      ;; Ensure user is registered
      (let ((user-data (unwrap! (map-get? users tx-sender) ERR_USER_NOT_FOUND)))
        (asserts! (get is-registered user-data) ERR_USER_NOT_FOUND)
      )
      
      ;; Transfer payment directly from user
      (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
      
      ;; Record payment
      (map-set payments payment-id {
        user: tx-sender,
        route-id: route-id,
        amount: fare-calculation,
        system-fee: system-fee,
        distance: distance,
        timestamp: (unwrap-panic (get-stacks-block-info? time stacks-block-height)),
        block-height: stacks-block-height,
        payment-method: "direct"
      })
      
      ;; Update user statistics
      (match (map-get? users tx-sender)
        user-data (map-set users tx-sender (merge user-data {
          total-payments: (+ (get total-payments user-data) u1),
          total-spent: (+ (get total-spent user-data) total-amount),
          last-payment-block: stacks-block-height
        }))
        false
      )
      
      ;; Update payment history
      (let ((current-history (default-to (list) (map-get? user-payment-history tx-sender))))
        (map-set user-payment-history tx-sender 
          (unwrap-panic (as-max-len? (append current-history payment-id) u200))
        )
      )
      
      ;; Update route and system statistics
      (match (map-get? routes route-id)
        route-info (map-set routes route-id (merge route-info {
          total-trips: (+ (get total-trips route-info) u1),
          total-revenue: (+ (get total-revenue route-info) fare-calculation)
        }))
        false
      )
      
      (var-set next-payment-id (+ payment-id u1))
      (var-set total-payments-processed (+ (var-get total-payments-processed) u1))
      (var-set total-revenue (+ (var-get total-revenue) fare-calculation))
      
      ;; Transfer system fee
      (try! (as-contract (stx-transfer? system-fee tx-sender (var-get system-fee-collector))))
      
      (ok payment-id)
    )
  )
)

;; Read-only Functions

;; Get user account information
(define-read-only (get-user-info (user principal))
  (map-get? users user)
)

;; Get user balance
(define-read-only (get-balance (user principal))
  (match (map-get? users user)
    user-data (ok (get balance user-data))
    ERR_USER_NOT_FOUND
  )
)

;; Get route information
(define-read-only (get-route-info (route-id uint))
  (map-get? routes route-id)
)

;; Get payment details
(define-read-only (get-payment-info (payment-id uint))
  (map-get? payments payment-id)
)

;; Get user payment history
(define-read-only (get-user-payment-history (user principal))
  (default-to (list) (map-get? user-payment-history user))
)

;; Calculate fare for a route and distance (preview)
(define-read-only (preview-fare (route-id uint) (distance uint))
  (match (map-get? routes route-id)
    route-data 
      (let (
        (base-fare (get base-fare route-data))
        (distance-cost (* distance (get distance-multiplier route-data)))
        (total-fare (+ base-fare distance-cost))
        (system-fee (/ (* total-fare SYSTEM_FEE_RATE) u10000))
      )
        (ok {
          base-fare: base-fare,
          distance-cost: distance-cost,
          total-fare: total-fare,
          system-fee: system-fee,
          total-amount: (+ total-fare system-fee)
        })
      )
    ERR_ROUTE_NOT_FOUND
  )
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-payments: (var-get total-payments-processed),
    total-revenue: (var-get total-revenue),
    total-routes: (- (var-get next-route-id) u1),
    emergency-stop: (var-get emergency-stop),
    fee-collector: (var-get system-fee-collector),
    system-fee-rate: SYSTEM_FEE_RATE
  })
)

;; Get route statistics
(define-read-only (get-route-stats (route-id uint))
  (match (map-get? routes route-id)
    route-data (ok {
      total-trips: (get total-trips route-data),
      total-revenue: (get total-revenue route-data),
      is-active: (get is-active route-data),
      created-block: (get created-block route-data)
    })
    ERR_ROUTE_NOT_FOUND
  )
)

;; List all active routes (returns route IDs)
(define-read-only (get-active-routes)
  (let (
    (max-route-id (var-get next-route-id))
  )
    (filter is-route-active (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
  )
)

;; Helper function to check if route is active
(define-private (is-route-active (route-id uint))
  (match (map-get? routes route-id)
    route-data (get is-active route-data)
    false
  )
)

;; title: movepay
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

