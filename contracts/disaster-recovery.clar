;; Disaster Recovery Contract
;; Supports disaster recovery and business continuity planning for cloud infrastructure

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-PLAN-NOT-FOUND (err u501))
(define-constant ERR-INVALID-RTO (err u502))
(define-constant ERR-INVALID-RPO (err u503))
(define-constant ERR-PLAN-ALREADY-EXISTS (err u504))
(define-constant ERR-BACKUP-NOT-FOUND (err u505))
(define-constant ERR-INVALID-PRIORITY (err u506))

;; Recovery status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-TESTING u2)
(define-constant STATUS-RECOVERING u3)
(define-constant STATUS-RECOVERED u4)
(define-constant STATUS-FAILED u5)

;; Priority levels
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; Data structures
(define-map recovery-plans
  { plan-id: (string-ascii 64) }
  {
    owner: principal,
    plan-name: (string-ascii 128),
    system-name: (string-ascii 128),
    recovery-time-objective: uint,  ;; RTO in minutes
    recovery-point-objective: uint, ;; RPO in minutes
    priority-level: uint,
    backup-frequency: uint,
    last-backup: (optional uint),
    last-test: (optional uint),
    status: uint,
    created-at: uint,
    updated-at: uint
  }
)

(define-map backup-records
  { backup-id: (string-ascii 64) }
  {
    plan-id: (string-ascii 64),
    backup-type: (string-ascii 32),
    data-size: uint,
    backup-location: (string-ascii 128),
    checksum: (string-ascii 64),
    backup-time: uint,
    retention-until: uint,
    verified: bool,
    restoration-tested: bool
  }
)

(define-map recovery-procedures
  { plan-id: (string-ascii 64), step-number: uint }
  {
    procedure-name: (string-ascii 128),
    description: (string-ascii 256),
    estimated-duration: uint,
    responsible-party: (string-ascii 64),
    dependencies: (list 5 uint),
    automation-available: bool
  }
)

(define-map disaster-incidents
  { incident-id: uint }
  {
    plan-id: (string-ascii 64),
    incident-type: (string-ascii 64),
    severity: uint,
    detected-at: uint,
    recovery-started: (optional uint),
    recovery-completed: (optional uint),
    actual-rto: (optional uint),
    actual-rpo: (optional uint),
    lessons-learned: (optional (string-ascii 256))
  }
)

;; Contract variables
(define-data-var contract-owner principal tx-sender)
(define-data-var incident-counter uint u0)
(define-data-var total-plans uint u0)

;; Read-only functions
(define-read-only (get-recovery-plan (plan-id (string-ascii 64)))
  (map-get? recovery-plans { plan-id: plan-id })
)

(define-read-only (get-backup-record (backup-id (string-ascii 64)))
  (map-get? backup-records { backup-id: backup-id })
)

(define-read-only (get-recovery-procedure (plan-id (string-ascii 64)) (step-number uint))
  (map-get? recovery-procedures { plan-id: plan-id, step-number: step-number })
)

(define-read-only (get-disaster-incident (incident-id uint))
  (map-get? disaster-incidents { incident-id: incident-id })
)

(define-read-only (is-valid-priority (priority uint))
  (and (>= priority PRIORITY-LOW) (<= priority PRIORITY-CRITICAL))
)

(define-read-only (is-rto-met (plan-id (string-ascii 64)) (actual-rto uint))
  (match (map-get? recovery-plans { plan-id: plan-id })
    plan (<= actual-rto (get recovery-time-objective plan))
    false
  )
)

(define-read-only (is-rpo-met (plan-id (string-ascii 64)) (actual-rpo uint))
  (match (map-get? recovery-plans { plan-id: plan-id })
    plan (<= actual-rpo (get recovery-point-objective plan))
    false
  )
)

;; Private functions
(define-private (is-plan-owner (plan-id (string-ascii 64)) (caller principal))
  (match (map-get? recovery-plans { plan-id: plan-id })
    plan (is-eq (get owner plan) caller)
    false
  )
)

(define-private (calculate-recovery-score (rto-met bool) (rpo-met bool) (priority uint))
  (let
    (
      (base-score u50)
      (rto-bonus (if rto-met u25 u0))
      (rpo-bonus (if rpo-met u25 u0))
      (priority-multiplier priority)
    )
    (* (+ base-score rto-bonus rpo-bonus) priority-multiplier)
  )
)

;; Public functions
(define-public (create-recovery-plan
  (plan-id (string-ascii 64))
  (plan-name (string-ascii 128))
  (system-name (string-ascii 128))
  (recovery-time-objective uint)
  (recovery-point-objective uint)
  (priority-level uint)
  (backup-frequency uint)
)
  (let
    (
      (caller tx-sender)
      (current-block block-height)
    )
    (asserts! (> recovery-time-objective u0) ERR-INVALID-RTO)
    (asserts! (> recovery-point-objective u0) ERR-INVALID-RPO)
    (asserts! (is-valid-priority priority-level) ERR-INVALID-PRIORITY)
    (asserts! (> backup-frequency u0) ERR-INVALID-RTO)
    (asserts! (is-none (map-get? recovery-plans { plan-id: plan-id })) ERR-PLAN-ALREADY-EXISTS)

    (map-set recovery-plans
      { plan-id: plan-id }
      {
        owner: caller,
        plan-name: plan-name,
        system-name: system-name,
        recovery-time-objective: recovery-time-objective,
        recovery-point-objective: recovery-point-objective,
        priority-level: priority-level,
        backup-frequency: backup-frequency,
        last-backup: none,
        last-test: none,
        status: STATUS-ACTIVE,
        created-at: current-block,
        updated-at: current-block
      }
    )

    (var-set total-plans (+ (var-get total-plans) u1))
    (ok plan-id)
  )
)

(define-public (record-backup
  (backup-id (string-ascii 64))
  (plan-id (string-ascii 64))
  (backup-type (string-ascii 32))
  (data-size uint)
  (backup-location (string-ascii 128))
  (checksum (string-ascii 64))
  (retention-days uint)
)
  (let
    (
      (caller tx-sender)
      (current-block block-height)
      (plan (unwrap! (map-get? recovery-plans { plan-id: plan-id }) ERR-PLAN-NOT-FOUND))
    )
    (asserts! (is-plan-owner plan-id caller) ERR-NOT-AUTHORIZED)
    (asserts! (> data-size u0) ERR-INVALID-RTO)
    (asserts! (> retention-days u0) ERR-INVALID-RTO)

    (map-set backup-records
      { backup-id: backup-id }
      {
        plan-id: plan-id,
        backup-type: backup-type,
        data-size: data-size,
        backup-location: backup-location,
        checksum: checksum,
        backup-time: current-block,
        retention-until: (+ current-block (* retention-days u144)),  ;; Assuming ~144 blocks per day
        verified: false,
        restoration-tested: false
      }
    )

    ;; Update plan's last backup time
    (map-set recovery-plans
      { plan-id: plan-id }
      (merge plan {
        last-backup: (some current-block),
        updated-at: current-block
      })
    )

    (ok backup-id)
  )
)

(define-public (add-recovery-procedure
  (plan-id (string-ascii 64))
  (step-number uint)
  (procedure-name (string-ascii 128))
  (description (string-ascii 256))
  (estimated-duration uint)
  (responsible-party (string-ascii 64))
  (dependencies (list 5 uint))
  (automation-available bool)
)
  (let
    (
      (caller tx-sender)
      (plan (unwrap! (map-get? recovery-plans { plan-id: plan-id }) ERR-PLAN-NOT-FOUND))
    )
    (asserts! (is-plan-owner plan-id caller) ERR-NOT-AUTHORIZED)
    (asserts! (> step-number u0) ERR-INVALID-RTO)
    (asserts! (> estimated-duration u0) ERR-INVALID-RTO)

    (map-set recovery-procedures
      { plan-id: plan-id, step-number: step-number }
      {
        procedure-name: procedure-name,
        description: description,
        estimated-duration: estimated-duration,
        responsible-party: responsible-party,
        dependencies: dependencies,
        automation-available: automation-available
      }
    )
    (ok true)
  )
)

(define-public (report-disaster
  (plan-id (string-ascii 64))
  (incident-type (string-ascii 64))
  (severity uint)
)
  (let
    (
      (caller tx-sender)
      (current-block block-height)
      (incident-id (var-get incident-counter))
      (plan (unwrap! (map-get? recovery-plans { plan-id: plan-id }) ERR-PLAN-NOT-FOUND))
    )
    (asserts! (is-plan-owner plan-id caller) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-priority severity) ERR-INVALID-PRIORITY)

    (map-set disaster-incidents
      { incident-id: incident-id }
      {
        plan-id: plan-id,
        incident-type: incident-type,
        severity: severity,
        detected-at: current-block,
        recovery-started: none,
        recovery-completed: none,
        actual-rto: none,
        actual-rpo: none,
        lessons-learned: none
      }
    )

    ;; Update plan status to recovering
    (map-set recovery-plans
      { plan-id: plan-id }
      (merge plan {
        status: STATUS-RECOVERING,
        updated-at: current-block
      })
    )

    (var-set incident-counter (+ incident-id u1))
    (ok incident-id)
  )
)

(define-public (complete-recovery
  (incident-id uint)
  (actual-rto uint)
  (actual-rpo uint)
  (lessons-learned (string-ascii 256))
)
  (let
    (
      (caller tx-sender)
      (current-block block-height)
      (incident (unwrap! (map-get? disaster-incidents { incident-id: incident-id }) ERR-PLAN-NOT-FOUND))
      (plan (unwrap! (map-get? recovery-plans { plan-id: (get plan-id incident) }) ERR-PLAN-NOT-FOUND))
    )
    (asserts! (is-plan-owner (get plan-id incident) caller) ERR-NOT-AUTHORIZED)
    (asserts! (> actual-rto u0) ERR-INVALID-RTO)
    (asserts! (> actual-rpo u0) ERR-INVALID-RPO)

    (map-set disaster-incidents
      { incident-id: incident-id }
      (merge incident {
        recovery-completed: (some current-block),
        actual-rto: (some actual-rto),
        actual-rpo: (some actual-rpo),
        lessons-learned: (some lessons-learned)
      })
    )

    ;; Update plan status back to active
    (map-set recovery-plans
      { plan-id: (get plan-id incident) }
      (merge plan {
        status: STATUS-RECOVERED,
        updated-at: current-block
      })
    )

    (ok true)
  )
)

;; Admin functions
(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)
