;; Tokenized Skill-Based Microtask Platform
;; A decentralized platform for completing verified digital tasks and earning token rewards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-already-claimed (err u105))
(define-constant err-deadline-passed (err u106))
(define-constant err-skill-too-low (err u107))
(define-constant err-invalid-amount (err u108))
(define-constant err-task-not-claimable (err u109))
(define-constant err-task-not-submitted (err u110))
(define-constant err-already-reviewed (err u111))
(define-constant err-not-reviewer (err u112))
(define-constant err-invalid-parameters (err u113))
(define-constant err-transfer-failed (err u114))

;; Task status definitions
(define-constant status-open u1)
(define-constant status-claimed u2)
(define-constant status-submitted u3)
(define-constant status-completed u4)
(define-constant status-cancelled u5)
(define-constant status-disputed u6)

;; Platform configuration
(define-data-var platform-fee-percent uint u5) ;; 5% default platform fee
(define-data-var reviewer-reward-percent uint u10) ;; 10% of task reward for reviewers
(define-data-var next-task-id uint u1)
(define-data-var platform-balance uint u0)
(define-data-var minimum-task-reward uint u1000000) ;; 1 STX minimum
(define-data-var maximum-task-duration uint u144) ;; ~24 hours in blocks

;; Data structures
(define-map tasks
  uint
  {
    creator: principal,
    worker: (optional principal),
    title: (string-ascii 100),
    description: (string-ascii 500),
    reward: uint,
    platform-fee: uint,
    required-skill-level: uint,
    status: uint,
    created-at: uint,
    deadline: uint,
    claimed-at: (optional uint),
    submitted-at: (optional uint),
    completed-at: (optional uint),
    submission-hash: (optional (buff 32)),
    reviewer: (optional principal)
  }
)

(define-map user-profiles
  principal
  {
    skill-level: uint,
    reputation-score: uint,
    tasks-completed: uint,
    tasks-created: uint,
    total-earned: uint,
    total-spent: uint,
    registration-block: uint,
    is-active: bool
  }
)

(define-map reviewers
  principal
  {
    is-authorized: bool,
    reviews-completed: uint,
    reputation: uint,
    authorized-at: uint
  }
)

(define-map task-reviews
  uint
  {
    reviewer: principal,
    approved: bool,
    review-notes: (string-ascii 200),
    reviewed-at: uint
  }
)

;; User profile management
(define-public (register-user (initial-skill-level uint))
  (begin
    (asserts! (<= initial-skill-level u10) err-invalid-parameters)
    (ok (map-set user-profiles tx-sender {
      skill-level: initial-skill-level,
      reputation-score: u0,
      tasks-completed: u0,
      tasks-created: u0,
      total-earned: u0,
      total-spent: u0,
      registration-block: stacks-block-height,
      is-active: true
    }))
  )
)

(define-public (update-skill-level (new-skill-level uint))
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? user-profiles caller) err-not-found))
    )
    (asserts! (<= new-skill-level u10) err-invalid-parameters)
    (ok (map-set user-profiles caller
      (merge profile { skill-level: new-skill-level })
    ))
  )
)

;; Reviewer management
(define-public (authorize-reviewer (reviewer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set reviewers reviewer {
      is-authorized: true,
      reviews-completed: u0,
      reputation: u100,
      authorized-at: stacks-block-height
    }))
  )
)

(define-public (revoke-reviewer (reviewer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let
      (
        (reviewer-data (unwrap! (map-get? reviewers reviewer) err-not-found))
      )
      (ok (map-set reviewers reviewer
        (merge reviewer-data { is-authorized: false })
      ))
    )
  )
)

;; Task creation and management
(define-public (create-task 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (reward uint)
    (required-skill-level uint)
    (duration-blocks uint)
  )
  (let
    (
      (caller tx-sender)
      (task-id (var-get next-task-id))
      (fee (/ (* reward (var-get platform-fee-percent)) u100))
      (total-cost (+ reward fee))
      (deadline (+ stacks-block-height duration-blocks))
    )
    (asserts! (>= reward (var-get minimum-task-reward)) err-invalid-amount)
    (asserts! (<= required-skill-level u10) err-invalid-parameters)
    (asserts! (<= duration-blocks (var-get maximum-task-duration)) err-invalid-parameters)
    (asserts! (> (len title) u0) err-invalid-parameters)
    (asserts! (> (len description) u0) err-invalid-parameters)
    
    ;; Transfer tokens to contract
    (unwrap! (stx-transfer? total-cost caller (as-contract tx-sender)) err-transfer-failed)
    
    ;; Create task
    (map-set tasks task-id {
      creator: caller,
      worker: none,
      title: title,
      description: description,
      reward: reward,
      platform-fee: fee,
      required-skill-level: required-skill-level,
      status: status-open,
      created-at: stacks-block-height,
      deadline: deadline,
      claimed-at: none,
      submitted-at: none,
      completed-at: none,
      submission-hash: none,
      reviewer: none
    })
    
    ;; Update creator profile
    (match (map-get? user-profiles caller)
      profile (map-set user-profiles caller
        (merge profile {
          tasks-created: (+ (get tasks-created profile) u1),
          total-spent: (+ (get total-spent profile) total-cost)
        })
      )
      (map-set user-profiles caller {
        skill-level: u1,
        reputation-score: u0,
        tasks-completed: u0,
        tasks-created: u1,
        total-earned: u0,
        total-spent: total-cost,
        registration-block: stacks-block-height,
        is-active: true
      })
    )
    
    (var-set next-task-id (+ task-id u1))
    (ok task-id)
  )
)

(define-public (claim-task (task-id uint))
  (let
    (
      (caller tx-sender)
      (task (unwrap! (map-get? tasks task-id) err-not-found))
      (worker-profile (unwrap! (map-get? user-profiles caller) err-not-found))
    )
    (asserts! (is-eq (get status task) status-open) err-task-not-claimable)
    (asserts! (< stacks-block-height (get deadline task)) err-deadline-passed)
    (asserts! (>= (get skill-level worker-profile) (get required-skill-level task)) err-skill-too-low)
    (asserts! (get is-active worker-profile) err-unauthorized)
    
    (ok (map-set tasks task-id
      (merge task {
        worker: (some caller),
        status: status-claimed,
        claimed-at: (some stacks-block-height)
      })
    ))
  )
)

(define-public (submit-task (task-id uint) (submission-hash (buff 32)))
  (let
    (
      (caller tx-sender)
      (task (unwrap! (map-get? tasks task-id) err-not-found))
    )
    (asserts! (is-eq (get status task) status-claimed) err-invalid-status)
    (asserts! (is-eq (some caller) (get worker task)) err-unauthorized)
    (asserts! (< stacks-block-height (get deadline task)) err-deadline-passed)
    
    (ok (map-set tasks task-id
      (merge task {
        status: status-submitted,
        submitted-at: (some stacks-block-height),
        submission-hash: (some submission-hash)
      })
    ))
  )
)

(define-public (review-task (task-id uint) (approved bool) (review-notes (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (task (unwrap! (map-get? tasks task-id) err-not-found))
      (reviewer-data (unwrap! (map-get? reviewers caller) err-not-reviewer))
      (worker (unwrap! (get worker task) err-not-found))
      (reward (get reward task))
      (reviewer-reward (/ (* reward (var-get reviewer-reward-percent)) u100))
      (worker-reward (- reward reviewer-reward))
    )
    (asserts! (get is-authorized reviewer-data) err-not-reviewer)
    (asserts! (is-eq (get status task) status-submitted) err-task-not-submitted)
    
    (if approved
      (begin
        ;; Pay worker
        (unwrap! (as-contract (stx-transfer? worker-reward tx-sender worker)) err-transfer-failed)
        ;; Pay reviewer
        (unwrap! (as-contract (stx-transfer? reviewer-reward tx-sender caller)) err-transfer-failed)
        ;; Update platform balance with fee
        (var-set platform-balance (+ (var-get platform-balance) (get platform-fee task)))
        
        ;; Update task
        (map-set tasks task-id
          (merge task {
            status: status-completed,
            completed-at: (some stacks-block-height),
            reviewer: (some caller)
          })
        )
        
        ;; Update worker profile
        (match (map-get? user-profiles worker)
          profile (map-set user-profiles worker
            (merge profile {
              tasks-completed: (+ (get tasks-completed profile) u1),
              total-earned: (+ (get total-earned profile) worker-reward),
              reputation-score: (+ (get reputation-score profile) u10)
            })
          )
          true
        )
        
        ;; Update reviewer profile
        (map-set reviewers caller
          (merge reviewer-data {
            reviews-completed: (+ (get reviews-completed reviewer-data) u1),
            reputation: (+ (get reputation reviewer-data) u5)
          })
        )
      )
      (begin
        ;; Rejection - refund creator minus platform fee
        (let ((refund-amount (get reward task)))
          (unwrap! (as-contract (stx-transfer? refund-amount tx-sender (get creator task))) err-transfer-failed)
        )
        
        ;; Update platform balance with fee
        (var-set platform-balance (+ (var-get platform-balance) (get platform-fee task)))
        
        ;; Update task
        (map-set tasks task-id
          (merge task {
            status: status-open,
            worker: none,
            claimed-at: none,
            submitted-at: none,
            submission-hash: none,
            reviewer: (some caller)
          })
        )
      )
    )
    
    ;; Record review
    (map-set task-reviews task-id {
      reviewer: caller,
      approved: approved,
      review-notes: review-notes,
      reviewed-at: stacks-block-height
    })
    
    (ok approved)
  )
)

(define-public (cancel-task (task-id uint))
  (let
    (
      (caller tx-sender)
      (task (unwrap! (map-get? tasks task-id) err-not-found))
      (refund-amount (+ (get reward task) (get platform-fee task)))
    )
    (asserts! (is-eq caller (get creator task)) err-unauthorized)
    (asserts! (is-eq (get status task) status-open) err-invalid-status)
    
    ;; Refund creator
    (unwrap! (as-contract (stx-transfer? refund-amount tx-sender caller)) err-transfer-failed)
    
    ;; Update task status
    (map-set tasks task-id
      (merge task { status: status-cancelled })
    )
    
    (ok true)
  )
)

(define-public (dispute-task (task-id uint))
  (let
    (
      (caller tx-sender)
      (task (unwrap! (map-get? tasks task-id) err-not-found))
    )
    (asserts! (or 
      (is-eq caller (get creator task))
      (is-eq (some caller) (get worker task))
    ) err-unauthorized)
    (asserts! (is-eq (get status task) status-submitted) err-invalid-status)
    
    (ok (map-set tasks task-id
      (merge task { status: status-disputed })
    ))
  )
)

;; Platform administration
(define-public (update-platform-fee (new-fee-percent uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percent u20) err-invalid-parameters)
    (ok (var-set platform-fee-percent new-fee-percent))
  )
)

(define-public (update-reviewer-reward (new-reward-percent uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-reward-percent u30) err-invalid-parameters)
    (ok (var-set reviewer-reward-percent new-reward-percent))
  )
)

(define-public (update-minimum-task-reward (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set minimum-task-reward new-minimum))
  )
)

(define-public (withdraw-platform-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get platform-balance)) err-insufficient-balance)
    (unwrap! (as-contract (stx-transfer? amount tx-sender contract-owner)) err-transfer-failed)
    (var-set platform-balance (- (var-get platform-balance) amount))
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-task (task-id uint))
  (ok (map-get? tasks task-id))
)

(define-read-only (get-user-profile (user principal))
  (ok (map-get? user-profiles user))
)

(define-read-only (get-reviewer-info (reviewer principal))
  (ok (map-get? reviewers reviewer))
)

(define-read-only (get-task-review (task-id uint))
  (ok (map-get? task-reviews task-id))
)

(define-read-only (get-platform-fee-percent)
  (ok (var-get platform-fee-percent))
)

(define-read-only (get-reviewer-reward-percent)
  (ok (var-get reviewer-reward-percent))
)

(define-read-only (get-platform-balance)
  (ok (var-get platform-balance))
)

(define-read-only (get-next-task-id)
  (ok (var-get next-task-id))
)

(define-read-only (get-minimum-task-reward)
  (ok (var-get minimum-task-reward))
)

(define-read-only (is-task-claimable (task-id uint))
  (match (map-get? tasks task-id)
    task (ok (and 
      (is-eq (get status task) status-open)
      (< stacks-block-height (get deadline task))
    ))
    err-not-found
  )
)

(define-read-only (can-user-claim-task (task-id uint) (user principal))
  (match (map-get? tasks task-id)
    task
      (match (map-get? user-profiles user)
        profile (ok (and
          (is-eq (get status task) status-open)
          (< stacks-block-height (get deadline task))
          (>= (get skill-level profile) (get required-skill-level task))
          (get is-active profile)
        ))
        (ok false)
      )
    err-not-found
  )
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: microtask-platform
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

