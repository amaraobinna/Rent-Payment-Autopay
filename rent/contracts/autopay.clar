;; Rent Payment Autopay Smart Contract
;; A robust system for automated rent payments with escrow and tenant management

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-payment-failed (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-property-inactive (err u107))
(define-constant err-payment-not-due (err u108))
(define-constant err-already-paid (err u109))
(define-constant err-invalid-property (err u110))

;; Data Variables
(define-data-var platform-fee-percent uint u2)
(define-data-var total-properties uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map properties
  { property-id: uint }
  {
    landlord: principal,
    rent-amount: uint,
    payment-day: uint,
    is-active: bool,
    property-address: (string-ascii 100),
    created-at: uint
  }
)

(define-map tenants
  { property-id: uint, tenant: principal }
  {
    deposit-balance: uint,
    auto-pay-enabled: bool,
    last-payment-date: uint,
    payments-made: uint,
    joined-at: uint
  }
)

(define-map payment-history
  { property-id: uint, tenant: principal, payment-id: uint }
  {
    amount: uint,
    payment-date: uint,
    period-month: uint,
    period-year: uint
  }
)

(define-map tenant-payment-count
  { property-id: uint, tenant: principal }
  { count: uint }
)

;; Private validation functions
(define-private (is-valid-property (property-id uint))
  (is-some (map-get? properties { property-id: property-id }))
)

(define-private (is-valid-tenant (property-id uint) (tenant principal))
  (is-some (map-get? tenants { property-id: property-id, tenant: tenant }))
)

;; Read-only functions
(define-read-only (get-property (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-tenant-info (property-id uint) (tenant principal))
  (map-get? tenants { property-id: property-id, tenant: tenant })
)

(define-read-only (get-payment-history (property-id uint) (tenant principal) (payment-id uint))
  (map-get? payment-history { property-id: property-id, tenant: tenant, payment-id: payment-id })
)

(define-read-only (get-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u100)
)

(define-read-only (is-payment-due (property-id uint) (tenant principal))
  (let (
    (tenant-data (unwrap! (get-tenant-info property-id tenant) false))
    (property (unwrap! (get-property property-id) false))
    (current-block block-height)
    (last-payment (get last-payment-date tenant-data))
    (payment-day (get payment-day property))
  )
    (>= (- current-block last-payment) (* payment-day u144))
  )
)

(define-read-only (get-contract-status)
  {
    paused: (var-get contract-paused),
    total-properties: (var-get total-properties),
    platform-fee: (var-get platform-fee-percent)
  }
)

;; Public functions
(define-public (create-property (rent-amount uint) (payment-day uint) (property-address (string-ascii 100)))
  (let (
    (property-id (+ (var-get total-properties) u1))
    (validated-address property-address)
  )
    (asserts! (> rent-amount u0) err-invalid-amount)
    (asserts! (and (>= payment-day u1) (<= payment-day u31)) err-invalid-amount)
    (asserts! (not (var-get contract-paused)) err-property-inactive)
    (asserts! (> (len validated-address) u0) err-invalid-amount)
    
    (map-set properties
      { property-id: property-id }
      {
        landlord: tx-sender,
        rent-amount: rent-amount,
        payment-day: payment-day,
        is-active: true,
        property-address: validated-address,
        created-at: block-height
      }
    )
    (var-set total-properties property-id)
    (ok property-id)
  )
)

(define-public (register-tenant (property-id uint) (deposit-amount uint))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
  )
    (asserts! (is-valid-property property-id) err-invalid-property)
    (asserts! (get is-active property) err-property-inactive)
    (asserts! (>= deposit-amount (get rent-amount property)) err-insufficient-balance)
    (asserts! (is-none (get-tenant-info property-id tx-sender)) err-already-exists)
    
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    
    (map-set tenants
      { property-id: property-id, tenant: tx-sender }
      {
        deposit-balance: deposit-amount,
        auto-pay-enabled: true,
        last-payment-date: u0,
        payments-made: u0,
        joined-at: block-height
      }
    )
    (map-set tenant-payment-count
      { property-id: property-id, tenant: tx-sender }
      { count: u0 }
    )
    (ok true)
  )
)

(define-public (deposit-funds (property-id uint) (amount uint))
  (let (
    (tenant-data (unwrap! (get-tenant-info property-id tx-sender) err-not-found))
    (new-balance (+ (get deposit-balance tenant-data) amount))
  )
    (asserts! (is-valid-property property-id) err-invalid-property)
    (asserts! (is-valid-tenant property-id tx-sender) err-not-found)
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (ok (map-set tenants
      { property-id: property-id, tenant: tx-sender }
      (merge tenant-data { deposit-balance: new-balance })
    ))
  )
)

(define-public (process-rent-payment (property-id uint) (tenant principal))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
    (tenant-data (unwrap! (get-tenant-info property-id tenant) err-not-found))
    (rent-amount (get rent-amount property))
    (platform-fee (get-platform-fee rent-amount))
    (landlord-amount (- rent-amount platform-fee))
    (payment-count (get count (default-to { count: u0 } 
      (map-get? tenant-payment-count { property-id: property-id, tenant: tenant }))))
    (new-payment-id (+ payment-count u1))
  )
    (asserts! (is-valid-property property-id) err-invalid-property)
    (asserts! (get is-active property) err-property-inactive)
    (asserts! (get auto-pay-enabled tenant-data) err-unauthorized)
    (asserts! (>= (get deposit-balance tenant-data) rent-amount) err-insufficient-balance)
    (asserts! (not (var-get contract-paused)) err-payment-failed)
    
    (try! (as-contract (stx-transfer? landlord-amount tx-sender (get landlord property))))
    (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
    
    (map-set tenants
      { property-id: property-id, tenant: tenant }
      (merge tenant-data {
        deposit-balance: (- (get deposit-balance tenant-data) rent-amount),
        last-payment-date: block-height,
        payments-made: (+ (get payments-made tenant-data) u1)
      })
    )
    
    (map-set payment-history
      { property-id: property-id, tenant: tenant, payment-id: new-payment-id }
      {
        amount: rent-amount,
        payment-date: block-height,
        period-month: u1,
        period-year: u2025
      }
    )
    
    (map-set tenant-payment-count
      { property-id: property-id, tenant: tenant }
      { count: new-payment-id }
    )
    (ok new-payment-id)
  )
)

(define-public (toggle-autopay (property-id uint))
  (let (
    (tenant-data (unwrap! (get-tenant-info property-id tx-sender) err-not-found))
    (new-status (not (get auto-pay-enabled tenant-data)))
  )
    (asserts! (is-valid-property property-id) err-invalid-property)
    (asserts! (is-valid-tenant property-id tx-sender) err-not-found)
    
    (ok (map-set tenants
      { property-id: property-id, tenant: tx-sender }
      (merge tenant-data { auto-pay-enabled: new-status })
    ))
  )
)

(define-public (withdraw-deposit (property-id uint))
  (let (
    (tenant-data (unwrap! (get-tenant-info property-id tx-sender) err-not-found))
    (balance (get deposit-balance tenant-data))
  )
    (asserts! (is-valid-property property-id) err-invalid-property)
    (asserts! (is-valid-tenant property-id tx-sender) err-not-found)
    (asserts! (> balance u0) err-insufficient-balance)
    (try! (as-contract (stx-transfer? balance tx-sender tx-sender)))
    
    (ok (map-set tenants
      { property-id: property-id, tenant: tx-sender }
      (merge tenant-data { deposit-balance: u0 })
    ))
  )
)

(define-public (update-rent-amount (property-id uint) (new-amount uint))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
  )
    (asserts! (is-valid-property property-id) err-invalid-property)
    (asserts! (is-eq tx-sender (get landlord property)) err-unauthorized)
    (asserts! (> new-amount u0) err-invalid-amount)
    
    (map-set properties
      { property-id: property-id }
      (merge property { rent-amount: new-amount })
    )
    (ok true)
  )
)

(define-public (deactivate-property (property-id uint))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
  )
    (asserts! (is-valid-property property-id) err-invalid-property)
    (asserts! (is-eq tx-sender (get landlord property)) err-unauthorized)
    
    (map-set properties
      { property-id: property-id }
      (merge property { is-active: false })
    )
    (ok true)
  )
)

;; Admin functions
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-amount)
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (ok true)
  )
)