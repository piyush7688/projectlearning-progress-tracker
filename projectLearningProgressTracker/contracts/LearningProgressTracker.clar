;; LearningProgress Tracker Contract
;; Gamified education tracking with NFT badges and achievement verification systems

;; Define the NFT for achievement badges
(define-non-fungible-token learning-badge uint)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-badge-id (err u102))
(define-constant err-badge-already-exists (err u103))
(define-constant err-achievement-not-found (err u104))
(define-constant err-invalid-score (err u105))

;; Data variables
(define-data-var next-badge-id uint u1)
(define-data-var total-achievements uint u0)

;; Data maps
;; Achievement definitions: badge-id -> {name, description, required-score, category}
(define-map achievements
  uint
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    required-score: uint,
    category: (string-ascii 30)
  }
)

;; User progress tracking: principal -> {total-score, badges-earned, last-activity}
(define-map user-progress
  principal
  {
    total-score: uint,
    badges-earned: (list 20 uint),
    last-activity: uint
  }
)

;; Badge ownership verification: badge-id -> principal
(define-map badge-owners uint principal)

;; Function 1: Award Achievement Badge
;; Awards an NFT badge to a learner based on their achievement
(define-public (award-achievement-badge (learner principal) (badge-id uint) (earned-score uint))
  (let
    (
      (achievement (unwrap! (map-get? achievements badge-id) err-achievement-not-found))
      (current-progress (default-to 
        {total-score: u0, badges-earned: (list), last-activity: u0}
        (map-get? user-progress learner)))
      (required-score (get required-score achievement))
    )
    
    ;; Verify the learner has achieved the required score
    (asserts! (>= earned-score required-score) err-invalid-score)
    
    ;; Check if badge already exists for this learner
    (asserts! (is-none (nft-get-owner? learning-badge badge-id)) err-badge-already-exists)
    
    ;; Mint the NFT badge to the learner
    (try! (nft-mint? learning-badge badge-id learner))
    
    ;; Update badge ownership mapping
    (map-set badge-owners badge-id learner)
    
    ;; Update user progress
    (let
      (
        (updated-badges (unwrap! (as-max-len? (append (get badges-earned current-progress) badge-id) u20) err-invalid-badge-id))
        (updated-score (+ (get total-score current-progress) earned-score))
      )
      (map-set user-progress learner
        {
          total-score: updated-score,
          badges-earned: updated-badges,
          last-activity: block-height
        }
      )
    )
    
    ;; Emit achievement event
    (print {
      event: "achievement-awarded",
      learner: learner,
      badge-id: badge-id,
      achievement-name: (get name achievement),
      score-earned: earned-score,
      block-height: block-height
    })
    
    (ok badge-id)
  )
)

;; Function 2: Verify Learning Achievement
;; Verifies and returns detailed information about a learner's achievements
(define-read-only (verify-learning-achievement (learner principal))
  (let
    (
      (progress (map-get? user-progress learner))
    )
    (match progress
      user-data
      (ok {
        learner: learner,
        total-score: (get total-score user-data),
        badges-count: (len (get badges-earned user-data)),
        badges-earned: (get badges-earned user-data),
        last-activity: (get last-activity user-data),
        verification-status: "verified",
        verification-timestamp: block-height
      })
      (ok {
        learner: learner,
        total-score: u0,
        badges-count: u0,
        badges-earned: (list),
        last-activity: u0,
        verification-status: "no-achievements",
        verification-timestamp: block-height
      })
    )
  )
)

;; Helper function: Create new achievement definition (only owner)
(define-public (create-achievement (name (string-ascii 50)) (description (string-ascii 200)) (required-score uint) (category (string-ascii 30)))
  (let
    (
      (badge-id (var-get next-badge-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> required-score u0) err-invalid-score)
    
    ;; Store achievement definition
    (map-set achievements badge-id
      {
        name: name,
        description: description,
        required-score: required-score,
        category: category
      }
    )
    
    ;; Increment counters
    (var-set next-badge-id (+ badge-id u1))
    (var-set total-achievements (+ (var-get total-achievements) u1))
    
    (ok badge-id)
  )
)

;; Read-only functions for data retrieval
(define-read-only (get-achievement-details (badge-id uint))
  (ok (map-get? achievements badge-id))
)

(define-read-only (get-user-progress (learner principal))
  (ok (map-get? user-progress learner))
)

(define-read-only (get-badge-owner (badge-id uint))
  (ok (nft-get-owner? learning-badge badge-id))
)

(define-read-only (get-total-achievements)
  (ok (var-get total-achievements))
)