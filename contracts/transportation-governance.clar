;; Transportation DAO - Decentralized Governance for Local Transport Operators
;; Allows motorcycle riders and bus operators to collectively govern fare pricing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-registered (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-invalid-vehicle-type (err u103))
(define-constant err-insufficient-stake (err u104))
(define-constant err-proposal-not-found (err u105))
(define-constant err-voting-closed (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-proposal-not-passed (err u108))
(define-constant err-proposal-already-executed (err u109))
(define-constant err-invalid-fare-amount (err u110))
(define-constant err-insufficient-quorum (err u111))
(define-constant err-not-verified (err u112))
(define-constant err-invalid-rating (err u113))
(define-constant err-no-revenue (err u114))
(define-constant err-transfer-failed (err u115))
(define-constant err-invalid-route (err u116))
(define-constant err-paused (err u117))

;; Data Variables
(define-data-var minimum-stake uint u1000000000)
(define-data-var proposal-threshold uint u100000000)
(define-data-var voting-period uint u1440)
(define-data-var execution-delay uint u144)
(define-data-var quorum-percentage uint u51)
(define-data-var total-operators uint u0)
(define-data-var total-active-operators uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var total-revenue-pool uint u0)
(define-data-var contract-paused bool false)

;; Vehicle type constants
(define-constant vehicle-motorcycle u1)
(define-constant vehicle-bus u2)
(define-constant vehicle-van u3)
(define-constant vehicle-tricycle u4)

;; Data Maps
(define-map operators
  principal
  {
    registered-at: uint,
    vehicle-type: uint,
    route-id: uint,
    is-verified: bool,
    is-active: bool,
    stake-amount: uint,
    trips-completed: uint,
    total-distance: uint,
    reputation-score: uint,
    total-earnings: uint,
    last-active-block: uint
  }
)

(define-map operator-votes
  { operator: principal, proposal-id: uint }
  { vote: bool, weight: uint, voted-at: uint }
)

(define-map fare-proposals
  uint
  {
    proposer: principal,
    vehicle-type: uint,
    base-fare: uint,
    per-km-rate: uint,
    description: (string-ascii 256),
    created-at: uint,
    voting-ends-at: uint,
    yes-votes: uint,
    no-votes: uint,
    total-voters: uint,
    executed: bool,
    passed: bool
  }
)

(define-map current-fares
  uint
  { base-fare: uint, per-km-rate: uint, updated-at: uint }
)

(define-map routes
  uint
  { name: (string-ascii 64), start-point: (string-ascii 64), end-point: (string-ascii 64), distance: uint, active: bool }
)

(define-map trip-records
  { operator: principal, trip-id: uint }
  { route-id: uint, distance: uint, fare-collected: uint, timestamp: uint, passenger-rating: uint }
)

(define-map operator-revenue
  principal
  { available: uint, claimed: uint, pending: uint }
)

;; Private Functions
(define-private (calculate-voting-power (operator principal))
  (let
    (
      (operator-data (unwrap! (map-get? operators operator) u0))
      (base-power u100)
      (reputation-bonus (/ (get reputation-score operator-data) u10))
      (trip-bonus (/ (get trips-completed operator-data) u5))
    )
    (+ base-power (+ reputation-bonus trip-bonus))
  )
)

(define-private (is-valid-vehicle-type (vehicle-type uint))
  (or
    (is-eq vehicle-type vehicle-motorcycle)
    (or
      (is-eq vehicle-type vehicle-bus)
      (or
        (is-eq vehicle-type vehicle-van)
        (is-eq vehicle-type vehicle-tricycle)
      )
    )
  )
)

(define-private (calculate-quorum (total-votes uint))
  (let
    (
      (required-votes (/ (* (var-get total-active-operators) (var-get quorum-percentage)) u100))
    )
    (>= total-votes required-votes)
  )
)


;; Public Functions - Operator Management
(define-public (register-operator (vehicle-type uint) (route-id uint) (stake-amount uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (is-none (map-get? operators caller)) err-already-registered)
    (asserts! (is-valid-vehicle-type vehicle-type) err-invalid-vehicle-type)
    (asserts! (>= stake-amount (var-get minimum-stake)) err-insufficient-stake)
    
    (try! (stx-transfer? stake-amount caller (as-contract tx-sender)))
    
    (map-set operators caller
      {
        registered-at: burn-block-height,
        vehicle-type: vehicle-type,
        route-id: route-id,
        is-verified: false,
        is-active: true,
        stake-amount: stake-amount,
        trips-completed: u0,
        total-distance: u0,
        reputation-score: u100,
        total-earnings: u0,
        last-active-block: burn-block-height
      }
    )
    
    (map-set operator-revenue caller
      { available: u0, claimed: u0, pending: u0 }
    )
    
    (var-set total-operators (+ (var-get total-operators) u1))
    (var-set total-active-operators (+ (var-get total-active-operators) u1))
    
    (ok true)
  )
)

(define-public (verify-operator (operator principal))
  (let
    (
      (operator-data (unwrap! (map-get? operators operator) err-not-registered))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-paused)
    
    (map-set operators operator
      (merge operator-data { is-verified: true })
    )
    
    (ok true)
  )
)

(define-public (deactivate-operator)
  (let
    (
      (caller tx-sender)
      (operator-data (unwrap! (map-get? operators caller) err-not-registered))
    )
    (asserts! (get is-active operator-data) err-not-registered)
    
    (map-set operators caller
      (merge operator-data { is-active: false })
    )
    
    (var-set total-active-operators (- (var-get total-active-operators) u1))
    
    (ok true)
  )
)

;; Public Functions - Fare Governance
(define-public (create-fare-proposal (vehicle-type uint) (base-fare uint) (per-km-rate uint) (description (string-ascii 256)))
  (let
    (
      (caller tx-sender)
      (operator-data (unwrap! (map-get? operators caller) err-not-registered))
      (new-proposal-id (+ (var-get proposal-counter) u1))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-verified operator-data) err-not-verified)
    (asserts! (get is-active operator-data) err-not-registered)
    (asserts! (is-valid-vehicle-type vehicle-type) err-invalid-vehicle-type)
    (asserts! (> base-fare u0) err-invalid-fare-amount)
    (asserts! (> per-km-rate u0) err-invalid-fare-amount)
    
    (map-set fare-proposals new-proposal-id
      {
        proposer: caller,
        vehicle-type: vehicle-type,
        base-fare: base-fare,
        per-km-rate: per-km-rate,
        description: description,
        created-at: burn-block-height,
        voting-ends-at: (+ burn-block-height (var-get voting-period)),
        yes-votes: u0,
        no-votes: u0,
        total-voters: u0,
        executed: false,
        passed: false
      }
    )
    
    (var-set proposal-counter new-proposal-id)
    
    (ok new-proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-yes bool))
  (let
    (
      (caller tx-sender)
      (operator-data (unwrap! (map-get? operators caller) err-not-registered))
      (proposal (unwrap! (map-get? fare-proposals proposal-id) err-proposal-not-found))
      (voting-power (calculate-voting-power caller))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-verified operator-data) err-not-verified)
    (asserts! (get is-active operator-data) err-not-registered)
    (asserts! (<= burn-block-height (get voting-ends-at proposal)) err-voting-closed)
    (asserts! (is-none (map-get? operator-votes { operator: caller, proposal-id: proposal-id })) err-already-voted)
    
    (map-set operator-votes
      { operator: caller, proposal-id: proposal-id }
      { vote: vote-yes, weight: voting-power, voted-at: burn-block-height }
    )
    
    (map-set fare-proposals proposal-id
      (merge proposal
        {
          yes-votes: (if vote-yes (+ (get yes-votes proposal) voting-power) (get yes-votes proposal)),
          no-votes: (if vote-yes (get no-votes proposal) (+ (get no-votes proposal) voting-power)),
          total-voters: (+ (get total-voters proposal) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? fare-proposals proposal-id) err-proposal-not-found))
      (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
      (vote-passed (> (get yes-votes proposal) (get no-votes proposal)))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> burn-block-height (get voting-ends-at proposal)) err-voting-closed)
    (asserts! (not (get executed proposal)) err-proposal-already-executed)
    (asserts! (calculate-quorum (get total-voters proposal)) err-insufficient-quorum)
    (asserts! vote-passed err-proposal-not-passed)
    (asserts! (>= burn-block-height (+ (get voting-ends-at proposal) (var-get execution-delay))) err-voting-closed)
    
    (map-set current-fares (get vehicle-type proposal)
      {
        base-fare: (get base-fare proposal),
        per-km-rate: (get per-km-rate proposal),
        updated-at: burn-block-height
      }
    )
    
    (map-set fare-proposals proposal-id
      (merge proposal { executed: true, passed: true })
    )
    
    (ok true)
  )
)

;; Public Functions - Trip Management
(define-public (record-trip (trip-id uint) (route-id uint) (distance uint) (fare-collected uint) (passenger-rating uint))
  (let
    (
      (caller tx-sender)
      (operator-data (unwrap! (map-get? operators caller) err-not-registered))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-verified operator-data) err-not-verified)
    (asserts! (get is-active operator-data) err-not-registered)
    (asserts! (<= passenger-rating u5) err-invalid-rating)
    
    (map-set trip-records
      { operator: caller, trip-id: trip-id }
      {
        route-id: route-id,
        distance: distance,
        fare-collected: fare-collected,
        timestamp: burn-block-height,
        passenger-rating: passenger-rating
      }
    )
    
    (map-set operators caller
      (merge operator-data
        {
          trips-completed: (+ (get trips-completed operator-data) u1),
          total-distance: (+ (get total-distance operator-data) distance),
          total-earnings: (+ (get total-earnings operator-data) fare-collected)
        }
      )
    )
    
    (let
      (
        (revenue-data (unwrap! (map-get? operator-revenue caller) err-not-registered))
        (dao-share (/ (* fare-collected u10) u100))
        (operator-share (- fare-collected dao-share))
      )
      (map-set operator-revenue caller
        (merge revenue-data
          { available: (+ (get available revenue-data) operator-share) }
        )
      )
      (var-set total-revenue-pool (+ (var-get total-revenue-pool) dao-share))
    )
    
    (ok true)
  )
)

;; Public Functions - Revenue Management
(define-public (claim-revenue)
  (let
    (
      (caller tx-sender)
      (revenue-data (unwrap! (map-get? operator-revenue caller) err-not-registered))
      (available-amount (get available revenue-data))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> available-amount u0) err-no-revenue)
    
    (try! (as-contract (stx-transfer? available-amount tx-sender caller)))
    
    (map-set operator-revenue caller
      (merge revenue-data
        {
          available: u0,
          claimed: (+ (get claimed revenue-data) available-amount)
        }
      )
    )
    
    (ok available-amount)
  )
)

;; Public Functions - Reputation Management
(define-public (update-reputation (operator principal) (new-score uint))
  (let
    (
      (operator-data (unwrap! (map-get? operators operator) err-not-registered))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-score u1000) err-invalid-rating)
    
    (map-set operators operator
      (merge operator-data { reputation-score: new-score })
    )
    
    (ok true)
  )
)

;; Administrative Functions
(define-public (create-route (route-id uint) (name (string-ascii 64)) (start-point (string-ascii 64)) (end-point (string-ascii 64)) (distance uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> distance u0) err-invalid-route)
    
    (map-set routes route-id
      {
        name: name,
        start-point: start-point,
        end-point: end-point,
        distance: distance,
        active: true
      }
    )
    
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

(define-public (update-minimum-stake (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set minimum-stake new-amount)
    (ok true)
  )
)

(define-public (update-voting-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set voting-period new-period)
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-operator-details (operator principal))
  (ok (map-get? operators operator))
)

(define-read-only (get-current-fare (vehicle-type uint))
  (ok (map-get? current-fares vehicle-type))
)

(define-read-only (get-proposal-status (proposal-id uint))
  (ok (map-get? fare-proposals proposal-id))
)

(define-read-only (get-operator-vote (operator principal) (proposal-id uint))
  (ok (map-get? operator-votes { operator: operator, proposal-id: proposal-id }))
)

(define-read-only (calculate-revenue-share (operator principal))
  (ok (map-get? operator-revenue operator))
)

(define-read-only (check-voting-power (operator principal))
  (ok (calculate-voting-power operator))
)

(define-read-only (get-trip-record (operator principal) (trip-id uint))
  (ok (map-get? trip-records { operator: operator, trip-id: trip-id }))
)

(define-read-only (get-route-details (route-id uint))
  (ok (map-get? routes route-id))
)

(define-read-only (get-dao-stats)
  (ok {
    total-operators: (var-get total-operators),
    active-operators: (var-get total-active-operators),
    total-proposals: (var-get proposal-counter),
    revenue-pool: (var-get total-revenue-pool),
    is-paused: (var-get contract-paused)
  })
)

(define-read-only (get-governance-parameters)
  (ok {
    minimum-stake: (var-get minimum-stake),
    proposal-threshold: (var-get proposal-threshold),
    voting-period: (var-get voting-period),
    execution-delay: (var-get execution-delay),
    quorum-percentage: (var-get quorum-percentage)
  })
)

(define-read-only (is-operator-verified (operator principal))
  (match (map-get? operators operator)
    operator-data (ok (get is-verified operator-data))
    (ok false)
  )
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: transportation-governance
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

