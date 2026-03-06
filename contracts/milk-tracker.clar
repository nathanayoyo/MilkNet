;; MilkNet - Blockchain Cooperative Dairy Smart Contract
;; A comprehensive milk production tracking system for dairy cooperatives

;; Constants for error handling
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FARMER-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PRODUCTION-DATA (err u102))
(define-constant ERR-BATCH-NOT-FOUND (err u103))
(define-constant ERR-INVALID-QUALITY-PARAMS (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-ALREADY-REGISTERED (err u106))
(define-constant ERR-BATCH-ALREADY-PROCESSED (err u107))
(define-constant ERR-INVALID-FARM-CAPACITY (err u108))
(define-constant ERR-PRODUCTION-LIMIT-EXCEEDED (err u109))

;; Contract owner (cooperative administrator)
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables for system management
(define-data-var next-farmer-id uint u1)
(define-data-var next-production-id uint u1)
(define-data-var next-batch-id uint u1)
(define-data-var total-cooperative-production uint u0)
(define-data-var cooperative-revenue uint u0)
(define-data-var base-price-per-liter uint u50) ;; 50 microSTX per liter base price

;; Quality grade multipliers (basis points: 10000 = 100%)
(define-constant PREMIUM-MULTIPLIER u12000)  ;; 120% of base price
(define-constant STANDARD-MULTIPLIER u10000) ;; 100% of base price
(define-constant BELOW-STANDARD-MULTIPLIER u8000) ;; 80% of base price

;; Quality thresholds
(define-constant MIN-FAT-CONTENT u300)      ;; 3.0%
(define-constant MAX-FAT-CONTENT u500)      ;; 5.0%
(define-constant MIN-PROTEIN-CONTENT u280)  ;; 2.8%
(define-constant MAX-PROTEIN-CONTENT u400)  ;; 4.0%
(define-constant MAX-SOMATIC-CELL-COUNT u400000)
(define-constant MAX-TEMPERATURE u4)        ;; 4 degrees C

;; Farmer profile data structure
(define-map farmers
  { farmer-id: uint }
  {
    owner: principal,
    farm-name: (string-ascii 64),
    location: (string-ascii 128),
    daily-capacity: uint,
    registration-height: uint,
    total-production: uint,
    total-revenue: uint,
    quality-score: uint,
    active: bool
  }
)

;; Production records
(define-map production-records
  { production-id: uint }
  {
    farmer-id: uint,
    production-date: (string-ascii 10),
    quantity-liters: uint,
    fat-content: uint,      ;; Basis points (380 = 3.8%)
    protein-content: uint,  ;; Basis points (320 = 3.2%)
    somatic-cell-count: uint,
    temperature: uint,      ;; Celsius
    quality-grade: (string-ascii 16),
    payment-amount: uint,
    recorded-height: uint
  }
)

;; Batch tracking for processing
(define-map batches
  { batch-id: uint }
  {
    farm-ids: (list 20 uint),
    batch-date: (string-ascii 10),
    total-quantity: uint,
    average-fat: uint,
    average-protein: uint,
    batch-quality: (string-ascii 16),
    processed: bool,
    processor: (optional principal),
    creation-height: uint
  }
)

;; Payment records for transparency
(define-map payment-history
  { payment-id: uint }
  {
    farmer-id: uint,
    production-id: uint,
    amount: uint,
    payment-date: (string-ascii 10),
    transaction-height: uint
  }
)

;; Maps for reverse lookups
(define-map farmer-by-principal principal uint)
(define-map daily-production-limit { farmer-id: uint, date: (string-ascii 10) } uint)

;; Private helper functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-farmer-owner (farmer-id uint))
  (match (map-get? farmers { farmer-id: farmer-id })
    farmer (is-eq tx-sender (get owner farmer))
    false
  )
)

(define-private (calculate-quality-grade (fat uint) (protein uint) (scc uint) (temp uint))
  (if (and 
        (>= fat u350) (<= fat u450)
        (>= protein u310) (<= protein u370)
        (<= scc u200000)
        (<= temp u2))
    "premium"
    (if (and
          (>= fat MIN-FAT-CONTENT) (<= fat MAX-FAT-CONTENT)
          (>= protein MIN-PROTEIN-CONTENT) (<= protein MAX-PROTEIN-CONTENT)
          (<= scc MAX-SOMATIC-CELL-COUNT)
          (<= temp MAX-TEMPERATURE))
      "standard"
      "below-standard"))
)

(define-private (get-quality-multiplier (grade (string-ascii 16)))
  (if (is-eq grade "premium")
    PREMIUM-MULTIPLIER
    (if (is-eq grade "standard")
      STANDARD-MULTIPLIER
      BELOW-STANDARD-MULTIPLIER))
)

(define-private (calculate-payment (quantity uint) (quality-grade (string-ascii 16)))
  (let ((base-payment (* quantity (var-get base-price-per-liter)))
        (multiplier (get-quality-multiplier quality-grade)))
    (/ (* base-payment multiplier) u10000))
)

(define-private (is-valid-quality-params (fat uint) (protein uint) (scc uint) (temp uint))
  (and
    (> fat u0) (< fat u1000)       ;; 0-10% fat content range
    (> protein u0) (< protein u1000) ;; 0-10% protein content range
    (> scc u0) (< scc u1000000)    ;; Reasonable SCC range
    (>= temp u0) (<= temp u10))    ;; 0-10 degrees C temperature range
)

;; Public functions for farmer management
(define-public (register-farmer (farm-name (string-ascii 64)) (location (string-ascii 128)) (daily-capacity uint))
  (let ((farmer-id (var-get next-farmer-id)))
    (asserts! (is-none (map-get? farmer-by-principal tx-sender)) ERR-ALREADY-REGISTERED)
    (asserts! (> daily-capacity u0) ERR-INVALID-FARM-CAPACITY)
    (asserts! (<= daily-capacity u10000) ERR-INVALID-FARM-CAPACITY)
    
    (map-set farmers
      { farmer-id: farmer-id }
      {
        owner: tx-sender,
        farm-name: farm-name,
        location: location,
        daily-capacity: daily-capacity,
        registration-height: stacks-block-height,
        total-production: u0,
        total-revenue: u0,
        quality-score: u10000,
        active: true
      }
    )
    
    (map-set farmer-by-principal tx-sender farmer-id)
    (var-set next-farmer-id (+ farmer-id u1))
    
    (ok farmer-id)
  )
)

(define-public (update-farmer-status (farmer-id uint) (active bool))
  (let ((farmer (unwrap! (map-get? farmers { farmer-id: farmer-id }) ERR-FARMER-NOT-FOUND)))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    
    (map-set farmers
      { farmer-id: farmer-id }
      (merge farmer { active: active })
    )
    
    (ok true)
  )
)

;; Production recording function
(define-public (record-production 
  (farmer-id uint)
  (production-date (string-ascii 10))
  (quantity-liters uint)
  (fat-content uint)
  (protein-content uint)
  (somatic-cell-count uint)
  (temperature uint))
  
  (let (
    (production-id (var-get next-production-id))
    (farmer (unwrap! (map-get? farmers { farmer-id: farmer-id }) ERR-FARMER-NOT-FOUND))
    (daily-key { farmer-id: farmer-id, date: production-date })
    (existing-daily (default-to u0 (map-get? daily-production-limit daily-key)))
  )
    
    ;; Validate caller is farmer owner or contract owner
    (asserts! (or (is-farmer-owner farmer-id) (is-contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (get active farmer) ERR-NOT-AUTHORIZED)
    
    ;; Validate production data
    (asserts! (> quantity-liters u0) ERR-INVALID-PRODUCTION-DATA)
    (asserts! (<= (+ existing-daily quantity-liters) (get daily-capacity farmer)) ERR-PRODUCTION-LIMIT-EXCEEDED)
    (asserts! (is-valid-quality-params fat-content protein-content somatic-cell-count temperature) ERR-INVALID-QUALITY-PARAMS)
    
    (let (
      (quality-grade (calculate-quality-grade fat-content protein-content somatic-cell-count temperature))
      (payment-amount (calculate-payment quantity-liters quality-grade))
    )
      
      ;; Record production
      (map-set production-records
        { production-id: production-id }
        {
          farmer-id: farmer-id,
          production-date: production-date,
          quantity-liters: quantity-liters,
          fat-content: fat-content,
          protein-content: protein-content,
          somatic-cell-count: somatic-cell-count,
          temperature: temperature,
          quality-grade: quality-grade,
          payment-amount: payment-amount,
          recorded-height: stacks-block-height
        }
      )
      
      ;; Update daily production limit
      (map-set daily-production-limit daily-key (+ existing-daily quantity-liters))
      
      ;; Update farmer totals
      (map-set farmers
        { farmer-id: farmer-id }
        (merge farmer {
          total-production: (+ (get total-production farmer) quantity-liters),
          total-revenue: (+ (get total-revenue farmer) payment-amount)
        })
      )
      
      ;; Update system totals
      (var-set total-cooperative-production (+ (var-get total-cooperative-production) quantity-liters))
      (var-set cooperative-revenue (+ (var-get cooperative-revenue) payment-amount))
      (var-set next-production-id (+ production-id u1))
      
      (ok production-id)
    )
  )
)

;; Batch creation for processing
(define-public (create-batch (farm-ids (list 20 uint)) (batch-date (string-ascii 10)))
  (let ((batch-id (var-get next-batch-id)))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> (len farm-ids) u0) ERR-INVALID-PRODUCTION-DATA)
    
    ;; Calculate batch totals
    (let (
      (batch-totals (fold calculate-batch-totals farm-ids { total-quantity: u0, total-fat: u0, total-protein: u0, farm-count: u0 }))
      (avg-fat (if (> (get farm-count batch-totals) u0) (/ (get total-fat batch-totals) (get farm-count batch-totals)) u0))
      (avg-protein (if (> (get farm-count batch-totals) u0) (/ (get total-protein batch-totals) (get farm-count batch-totals)) u0))
      (batch-quality (calculate-quality-grade avg-fat avg-protein u200000 u2))
    )
      
      (map-set batches
        { batch-id: batch-id }
        {
          farm-ids: farm-ids,
          batch-date: batch-date,
          total-quantity: (get total-quantity batch-totals),
          average-fat: avg-fat,
          average-protein: avg-protein,
          batch-quality: batch-quality,
          processed: false,
          processor: none,
          creation-height: stacks-block-height
        }
      )
      
      (var-set next-batch-id (+ batch-id u1))
      (ok batch-id)
    )
  )
)

;; Helper function for batch calculation
(define-private (calculate-batch-totals (farm-id uint) (totals { total-quantity: uint, total-fat: uint, total-protein: uint, farm-count: uint }))
  (match (map-get? farmers { farmer-id: farm-id })
    farmer {
      total-quantity: (+ (get total-quantity totals) (get total-production farmer)),
      total-fat: (+ (get total-fat totals) u380), ;; Default fat content for calculation
      total-protein: (+ (get total-protein totals) u320), ;; Default protein content
      farm-count: (+ (get farm-count totals) u1)
    }
    totals
  )
)

;; Process batch
(define-public (process-batch (batch-id uint) (processor principal))
  (let ((batch (unwrap! (map-get? batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND)))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (get processed batch)) ERR-BATCH-ALREADY-PROCESSED)
    
    (map-set batches
      { batch-id: batch-id }
      (merge batch {
        processed: true,
        processor: (some processor)
      })
    )
    
    (ok true)
  )
)

;; Administrative functions
(define-public (update-base-price (new-price uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-PRODUCTION-DATA)
    (var-set base-price-per-liter new-price)
    (ok true)
  )
)

;; Read-only functions for data retrieval
(define-read-only (get-farmer (farmer-id uint))
  (map-get? farmers { farmer-id: farmer-id })
)

(define-read-only (get-production-record (production-id uint))
  (map-get? production-records { production-id: production-id })
)

(define-read-only (get-batch (batch-id uint))
  (map-get? batches { batch-id: batch-id })
)

(define-read-only (get-farmer-by-principal (farmer-principal principal))
  (map-get? farmer-by-principal farmer-principal)
)

(define-read-only (get-cooperative-stats)
  {
    total-production: (var-get total-cooperative-production),
    total-revenue: (var-get cooperative-revenue),
    base-price: (var-get base-price-per-liter),
    total-farmers: (- (var-get next-farmer-id) u1),
    total-productions: (- (var-get next-production-id) u1),
    total-batches: (- (var-get next-batch-id) u1)
  }
)

(define-read-only (get-daily-production (farmer-id uint) (date (string-ascii 10)))
  (default-to u0 (map-get? daily-production-limit { farmer-id: farmer-id, date: date }))
)

(define-read-only (calculate-farmer-payment (farmer-id uint) (quantity uint) (fat uint) (protein uint) (scc uint) (temp uint))
  (let ((quality-grade (calculate-quality-grade fat protein scc temp)))
    {
      quality-grade: quality-grade,
      payment-amount: (calculate-payment quantity quality-grade)
    }
  )
)

;; title: milk-tracker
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

