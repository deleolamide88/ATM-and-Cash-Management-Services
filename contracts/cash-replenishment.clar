;; Cash Replenishment Contract
;; Manages ATM cash inventory, replenishment scheduling, and delivery coordination

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-INPUT (err u201))
(define-constant ERR-SCHEDULE-NOT-FOUND (err u202))
(define-constant ERR-INSUFFICIENT-FUNDS (err u203))
(define-constant ERR-SCHEDULE-ALREADY-EXISTS (err u204))
(define-constant ERR-DELIVERY-FAILED (err u205))

;; Data Variables
(define-data-var total-schedules uint u0)
(define-data-var emergency-threshold uint u10000) ;; Minimum cash before emergency replenishment

;; Data Maps
(define-map replenishment-schedules
  { schedule-id: uint }
  {
    atm-id: (string-ascii 20),
    amount: uint,
    scheduled-block: uint,
    status: (string-ascii 20), ;; "pending", "in-transit", "completed", "failed"
    delivery-agent: (optional principal),
    created-by: principal,
    created-at: uint
  }
)

(define-map atm-cash-levels
  { atm-id: (string-ascii 20) }
  {
    current-amount: uint,
    target-amount: uint,
    last-replenishment: uint,
    replenishment-frequency: uint ;; blocks between replenishments
  }
)

(define-map delivery-agents
  { agent: principal }
  {
    authorized: bool,
    total-deliveries: uint,
    successful-deliveries: uint,
    current-routes: uint
  }
)

(define-map delivery-routes
  { route-id: uint }
  {
    agent: principal,
    atm-list: (list 10 (string-ascii 20)),
    total-amount: uint,
    status: (string-ascii 20), ;; "planned", "active", "completed"
    estimated-completion: uint
  }
)

;; Public Functions

;; Schedule cash replenishment for an ATM
(define-public (schedule-replenishment (atm-id (string-ascii 20)) (amount uint) (blocks-until-delivery uint))
  (let (
    (schedule-id (+ (var-get total-schedules) u1))
    (delivery-block (+ block-height blocks-until-delivery))
  )
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    (asserts! (> blocks-until-delivery u0) ERR-INVALID-INPUT)
    (asserts! (> (len atm-id) u0) ERR-INVALID-INPUT)

    (map-set replenishment-schedules
      { schedule-id: schedule-id }
      {
        atm-id: atm-id,
        amount: amount,
        scheduled-block: delivery-block,
        status: "pending",
        delivery-agent: none,
        created-by: tx-sender,
        created-at: block-height
      }
    )

    (var-set total-schedules schedule-id)
    (ok schedule-id)
  )
)

;; Set cash level targets for an ATM
(define-public (set-cash-targets (atm-id (string-ascii 20)) (target-amount uint) (frequency uint))
  (begin
    (asserts! (> target-amount u0) ERR-INVALID-INPUT)
    (asserts! (> frequency u0) ERR-INVALID-INPUT)

    (map-set atm-cash-levels
      { atm-id: atm-id }
      {
        current-amount: u0, ;; Will be updated by ATM management contract
        target-amount: target-amount,
        last-replenishment: block-height,
        replenishment-frequency: frequency
      }
    )
    (ok true)
  )
)

;; Authorize delivery agent
(define-public (authorize-delivery-agent (agent principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    (map-set delivery-agents
      { agent: agent }
      {
        authorized: true,
        total-deliveries: u0,
        successful-deliveries: u0,
        current-routes: u0
      }
    )
    (ok true)
  )
)

;; Assign delivery agent to replenishment schedule
(define-public (assign-delivery-agent (schedule-id uint) (agent principal))
  (let (
    (schedule-data (unwrap! (map-get? replenishment-schedules { schedule-id: schedule-id }) ERR-SCHEDULE-NOT-FOUND))
    (agent-data (unwrap! (map-get? delivery-agents { agent: agent }) ERR-NOT-AUTHORIZED))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized agent-data) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status schedule-data) "pending") ERR-INVALID-INPUT)

    (map-set replenishment-schedules
      { schedule-id: schedule-id }
      (merge schedule-data {
        delivery-agent: (some agent),
        status: "in-transit"
      })
    )

    ;; Update agent stats
    (map-set delivery-agents
      { agent: agent }
      (merge agent-data {
        total-deliveries: (+ (get total-deliveries agent-data) u1),
        current-routes: (+ (get current-routes agent-data) u1)
      })
    )

    (ok true)
  )
)

;; Complete replenishment delivery
(define-public (complete-replenishment (schedule-id uint) (success bool))
  (let (
    (schedule-data (unwrap! (map-get? replenishment-schedules { schedule-id: schedule-id }) ERR-SCHEDULE-NOT-FOUND))
    (agent (unwrap! (get delivery-agent schedule-data) ERR-NOT-AUTHORIZED))
    (agent-data (unwrap! (map-get? delivery-agents { agent: agent }) ERR-NOT-AUTHORIZED))
  )
    (asserts! (or (is-eq tx-sender agent) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status schedule-data) "in-transit") ERR-INVALID-INPUT)

    ;; Update schedule status
    (map-set replenishment-schedules
      { schedule-id: schedule-id }
      (merge schedule-data {
        status: (if success "completed" "failed")
      })
    )

    ;; Update agent stats
    (map-set delivery-agents
      { agent: agent }
      (merge agent-data {
        successful-deliveries: (if success
          (+ (get successful-deliveries agent-data) u1)
          (get successful-deliveries agent-data)
        ),
        current-routes: (- (get current-routes agent-data) u1)
      })
    )

    ;; Update ATM cash level if successful
    (if success
      (match (map-get? atm-cash-levels { atm-id: (get atm-id schedule-data) })
        cash-data (map-set atm-cash-levels
          { atm-id: (get atm-id schedule-data) }
          (merge cash-data {
            current-amount: (+ (get current-amount cash-data) (get amount schedule-data)),
            last-replenishment: block-height
          })
        )
        true ;; No existing cash level data
      )
      true
    )

    (ok success)
  )
)

;; Create optimized delivery route
(define-public (create-delivery-route (agent principal) (atm-list (list 10 (string-ascii 20))))
  (let (
    (route-id (+ (var-get total-schedules) u1))
    (agent-data (unwrap! (map-get? delivery-agents { agent: agent }) ERR-NOT-AUTHORIZED))
    (total-amount (fold calculate-route-amount atm-list u0))
  )
    (asserts! (get authorized agent-data) ERR-NOT-AUTHORIZED)
    (asserts! (> (len atm-list) u0) ERR-INVALID-INPUT)

    (map-set delivery-routes
      { route-id: route-id }
      {
        agent: agent,
        atm-list: atm-list,
        total-amount: total-amount,
        status: "planned",
        estimated-completion: (+ block-height u144) ;; 24 hours estimate
      }
    )

    (ok route-id)
  )
)

;; Emergency replenishment trigger
(define-public (trigger-emergency-replenishment (atm-id (string-ascii 20)))
  (let (
    (cash-data (unwrap! (map-get? atm-cash-levels { atm-id: atm-id }) ERR-INVALID-INPUT))
    (emergency-amount (get target-amount cash-data))
  )
    (asserts! (< (get current-amount cash-data) (var-get emergency-threshold)) ERR-INVALID-INPUT)

    ;; Create emergency schedule with priority
    (schedule-replenishment atm-id emergency-amount u6) ;; 1 hour priority delivery
  )
)

;; Private Functions

;; Calculate total amount for delivery route
(define-private (calculate-route-amount (atm-id (string-ascii 20)) (acc uint))
  (match (map-get? atm-cash-levels { atm-id: atm-id })
    cash-data (+ acc (- (get target-amount cash-data) (get current-amount cash-data)))
    acc
  )
)

;; Read-only Functions

;; Get replenishment schedule
(define-read-only (get-replenishment-schedule (schedule-id uint))
  (map-get? replenishment-schedules { schedule-id: schedule-id })
)

;; Get ATM cash levels
(define-read-only (get-cash-levels (atm-id (string-ascii 20)))
  (map-get? atm-cash-levels { atm-id: atm-id })
)

;; Get delivery agent info
(define-read-only (get-delivery-agent-info (agent principal))
  (map-get? delivery-agents { agent: agent })
)

;; Get delivery route
(define-read-only (get-delivery-route (route-id uint))
  (map-get? delivery-routes { route-id: route-id })
)

;; Check if ATM needs replenishment
(define-read-only (needs-replenishment (atm-id (string-ascii 20)))
  (match (map-get? atm-cash-levels { atm-id: atm-id })
    cash-data (ok (or
      (< (get current-amount cash-data) (var-get emergency-threshold))
      (> (- block-height (get last-replenishment cash-data)) (get replenishment-frequency cash-data))
    ))
    (err ERR-INVALID-INPUT)
  )
)

;; Get total scheduled replenishments
(define-read-only (get-total-schedules)
  (ok (var-get total-schedules))
)

;; Get emergency threshold
(define-read-only (get-emergency-threshold)
  (ok (var-get emergency-threshold))
)

;; Calculate replenishment amount needed
(define-read-only (calculate-replenishment-needed (atm-id (string-ascii 20)))
  (match (map-get? atm-cash-levels { atm-id: atm-id })
    cash-data (ok (- (get target-amount cash-data) (get current-amount cash-data)))
    (err ERR-INVALID-INPUT)
  )
)

;; Get agent success rate
(define-read-only (get-agent-success-rate (agent principal))
  (match (map-get? delivery-agents { agent: agent })
    agent-data (if (> (get total-deliveries agent-data) u0)
      (ok (/ (* (get successful-deliveries agent-data) u100) (get total-deliveries agent-data)))
      (ok u0)
    )
    (err ERR-NOT-AUTHORIZED)
  )
)
