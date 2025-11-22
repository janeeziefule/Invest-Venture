;; Investment Crowdfunding Platform - Decentralized Project Funding with Returns
;; This contract enables entrepreneurs to launch investment campaigns where backers
;; contribute funds in exchange for projected returns on successful projects.
;; Features include campaign management, investor tracking, return distribution,
;; and automatic refunds for failed campaigns.

;; Error constants for transaction validation and security
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-EXISTS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-CAMPAIGN-CLOSED (err u104))
(define-constant ERR-GOAL-NOT-REACHED (err u105))
(define-constant ERR-ALREADY-WITHDRAWN (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-DEADLINE-PASSED (err u108))
(define-constant ERR-DEADLINE-NOT-REACHED (err u109))
(define-constant ERR-ZERO-AMOUNT (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-INVALID-ID (err u112))

;; Platform configuration and operational parameters
(define-constant contract-owner tx-sender)
(define-constant platform-fee-percentage u250)
(define-constant max-campaign-id u1000000)
(define-constant min-title-length u1)
(define-constant min-description-length u10)

;; Global state variables for platform operations
(define-data-var next-campaign-id uint u1)
(define-data-var total-fees-collected uint u0)

;; Investor profile tracking investment activity and platform reputation
(define-map investor-accounts 
  principal 
  {
    total-invested: uint,
    campaigns-launched: uint,
    reputation-score: uint,
    is-verified: bool
  }
)

;; Core campaign data containing project information and funding status
(define-map project-campaigns 
  uint 
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    amount-raised: uint,
    deadline: uint,
    is-active: bool,
    goal-reached: bool,
    returns-distributed: bool,
    min-investment: uint,
    return-rate: uint,
    backer-count: uint
  }
)

;; Individual investment records for each backer per campaign
(define-map investments 
  {investor: principal, campaign-id: uint}
  {
    amount: uint,
    timestamp: uint,
    claimed: bool
  }
)

;; Sequential list of backers for each campaign to enable distribution
(define-map campaign-backers
  {campaign-id: uint, index: uint}
  principal
)

;; Total number of unique backers per campaign
(define-map backer-counts
  uint
  uint
)

;; Validates string length against minimum requirement
(define-private (is-valid-string (text (string-ascii 500)) (min-length uint))
  (and 
    (>= (len text) min-length)
    (> (len text) u0)
  )
)

;; Checks if campaign ID is within valid range
(define-private (is-valid-campaign-id (id uint))
  (and 
    (> id u0)
    (<= id max-campaign-id)
  )
)

;; Retrieves campaign data with validation
(define-private (get-campaign-safe (id uint))
  (begin
    (asserts! (is-valid-campaign-id id) ERR-INVALID-ID)
    (ok (unwrap! (map-get? project-campaigns id) ERR-NOT-FOUND))
  )
)

;; Returns investor account data or default values
(define-read-only (get-investor-profile (address principal))
  (default-to 
    {
      total-invested: u0,
      campaigns-launched: u0,
      reputation-score: u0,
      is-verified: false
    }
    (map-get? investor-accounts address)
  )
)

;; Retrieves complete campaign information by ID
(define-read-only (get-campaign-info (id uint))
  (if (is-valid-campaign-id id)
    (map-get? project-campaigns id)
    none
  )
)

;; Returns investment details for specific investor and campaign
(define-read-only (get-investment-details (investor principal) (id uint))
  (if (is-valid-campaign-id id)
    (map-get? investments {investor: investor, campaign-id: id})
    none
  )
)

;; Returns total platform fees collected
(define-read-only (get-platform-fees)
  (var-get total-fees-collected)
)

;; Returns next available campaign ID
(define-read-only (get-next-id)
  (var-get next-campaign-id)
)

;; Checks if campaign has met its funding goal
(define-read-only (is-goal-met (id uint))
  (match (get-campaign-info id)
    campaign (>= (get amount-raised campaign) (get funding-goal campaign))
    false
  )
)

;; Calculates expected returns based on investment amount and campaign rate
(define-read-only (calculate-returns (id uint) (investment-amount uint))
  (match (get-campaign-info id)
    campaign 
      (let 
        (
          (rate (get return-rate campaign))
          (returns (/ (* investment-amount rate) u10000))
        )
        (ok returns)
      )
    (err ERR-NOT-FOUND)
  )
)

;; Gets backer address at specific index for a campaign
(define-read-only (get-backer-at-index (id uint) (index uint))
  (if (is-valid-campaign-id id)
    (map-get? campaign-backers {campaign-id: id, index: index})
    none
  )
)

;; Returns total number of unique backers for a campaign
(define-read-only (get-total-backers (id uint))
  (if (is-valid-campaign-id id)
    (default-to u0 (map-get? backer-counts id))
    u0
  )
)

;; Initializes or updates user account and increases reputation
(define-public (register-account)
  (let 
    (
      (current-profile (get-investor-profile tx-sender))
    )
    (ok (map-set investor-accounts tx-sender
      (merge current-profile {reputation-score: (+ (get reputation-score current-profile) u10)})
    ))
  )
)

;; Creates new investment campaign with full validation
(define-public (create-campaign 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (goal uint)
  (deadline-height uint)
  (minimum-contribution uint)
  (expected-returns uint)
)
  (let 
    (
      (campaign-id (var-get next-campaign-id))
      (creator-profile (get-investor-profile tx-sender))
    )
    ;; Input validation
    (asserts! (is-valid-string title min-title-length) ERR-INVALID-INPUT)
    (asserts! (is-valid-string description min-description-length) ERR-INVALID-INPUT)
    (asserts! (> goal u0) ERR-INVALID-AMOUNT)
    (asserts! (> deadline-height block-height) ERR-DEADLINE-PASSED)
    (asserts! (> minimum-contribution u0) ERR-ZERO-AMOUNT)
    (asserts! (<= expected-returns u10000) ERR-INVALID-AMOUNT)
    (asserts! (< campaign-id max-campaign-id) ERR-INVALID-ID)
    
    ;; Store campaign data
    (map-set project-campaigns campaign-id
      {
        creator: tx-sender,
        title: title,
        description: description,
        funding-goal: goal,
        amount-raised: u0,
        deadline: deadline-height,
        is-active: true,
        goal-reached: false,
        returns-distributed: false,
        min-investment: minimum-contribution,
        return-rate: expected-returns,
        backer-count: u0
      }
    )
    
    ;; Initialize backer tracking
    (map-set backer-counts campaign-id u0)
    
    ;; Update creator profile
    (map-set investor-accounts tx-sender
      (merge creator-profile {
        campaigns-launched: (+ (get campaigns-launched creator-profile) u1),
        reputation-score: (+ (get reputation-score creator-profile) u20)
      })
    )
    
    ;; Increment campaign ID counter
    (var-set next-campaign-id (+ campaign-id u1))
    
    (ok campaign-id)
  )
)

;; Allows investors to fund active campaigns
(define-public (invest (id uint) (amount uint))
  (let 
    (
      (campaign (try! (get-campaign-safe id)))
      (existing-investment (map-get? investments {investor: tx-sender, campaign-id: id}))
      (investor-profile (get-investor-profile tx-sender))
      (fee (/ (* amount platform-fee-percentage) u10000))
      (net-amount (- amount fee))
    )
    ;; Validate campaign status and investment
    (asserts! (get is-active campaign) ERR-CAMPAIGN-CLOSED)
    (asserts! (< block-height (get deadline campaign)) ERR-DEADLINE-PASSED)
    (asserts! (>= amount (get min-investment campaign)) ERR-INVALID-AMOUNT)
    (asserts! (> amount u0) ERR-ZERO-AMOUNT)
    
    ;; Transfer funds to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Add fee to platform treasury
    (var-set total-fees-collected (+ (var-get total-fees-collected) fee))
    
    ;; Update or create investment record
    (match existing-investment
      prev-investment
        ;; Add to existing investment
        (map-set investments {investor: tx-sender, campaign-id: id}
          {
            amount: (+ (get amount prev-investment) net-amount),
            timestamp: block-height,
            claimed: false
          }
        )
      ;; Create new investment and register backer
      (begin
        (map-set investments {investor: tx-sender, campaign-id: id}
          {
            amount: net-amount,
            timestamp: block-height,
            claimed: false
          }
        )
        ;; Add to backer list
        (let ((current-count (get-total-backers id)))
          (map-set campaign-backers 
            {campaign-id: id, index: current-count}
            tx-sender
          )
          (map-set backer-counts id (+ current-count u1))
        )
        ;; Increment backer count
        (map-set project-campaigns id
          (merge campaign {backer-count: (+ (get backer-count campaign) u1)})
        )
      )
    )
    
    ;; Update campaign totals
    (let ((new-total (+ (get amount-raised campaign) net-amount)))
      (map-set project-campaigns id
        (merge campaign {
          amount-raised: new-total,
          goal-reached: (>= new-total (get funding-goal campaign))
        })
      )
    )
    
    ;; Update investor profile
    (map-set investor-accounts tx-sender
      (merge investor-profile {
        total-invested: (+ (get total-invested investor-profile) net-amount),
        reputation-score: (+ (get reputation-score investor-profile) u5)
      })
    )
    
    (ok true)
  )
)

;; Campaign creator withdraws funds after reaching goal
(define-public (withdraw-funds (id uint))
  (let 
    (
      (campaign (try! (get-campaign-safe id)))
      (withdrawal (get amount-raised campaign))
    )
    ;; Verify authorization and campaign status
    (asserts! (is-eq tx-sender (get creator campaign)) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active campaign) ERR-CAMPAIGN-CLOSED)
    (asserts! (get goal-reached campaign) ERR-GOAL-NOT-REACHED)
    
    ;; Transfer raised funds to creator
    (try! (as-contract (stx-transfer? withdrawal tx-sender (get creator campaign))))
    
    ;; Close campaign
    (map-set project-campaigns id
      (merge campaign {is-active: false})
    )
    
    (ok withdrawal)
  )
)

;; Creator enables return claims for investors
(define-public (distribute-returns (id uint))
  (let 
    (
      (campaign (try! (get-campaign-safe id)))
    )
    ;; Verify authorization and status
    (asserts! (is-eq tx-sender (get creator campaign)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-active campaign)) ERR-CAMPAIGN-CLOSED)
    (asserts! (not (get returns-distributed campaign)) ERR-ALREADY-WITHDRAWN)
    
    ;; Enable return claims
    (map-set project-campaigns id
      (merge campaign {returns-distributed: true})
    )
    
    (ok true)
  )
)

;; Investors claim their returns from successful campaign
(define-public (claim-returns (id uint))
  (let 
    (
      (campaign (try! (get-campaign-safe id)))
      (investment (unwrap! (map-get? investments {investor: tx-sender, campaign-id: id}) ERR-NOT-FOUND))
      (payout (unwrap! (calculate-returns id (get amount investment)) ERR-INVALID-AMOUNT))
    )
    ;; Verify returns are available
    (asserts! (get returns-distributed campaign) ERR-GOAL-NOT-REACHED)
    (asserts! (not (get claimed investment)) ERR-ALREADY-WITHDRAWN)
    
    ;; Transfer returns to investor
    (try! (as-contract (stx-transfer? payout tx-sender tx-sender)))
    
    ;; Mark as claimed
    (map-set investments {investor: tx-sender, campaign-id: id}
      (merge investment {claimed: true})
    )
    
    (ok payout)
  )
)

;; Investors reclaim funds from failed campaigns
(define-public (claim-refund (id uint))
  (let 
    (
      (campaign (try! (get-campaign-safe id)))
      (investment (unwrap! (map-get? investments {investor: tx-sender, campaign-id: id}) ERR-NOT-FOUND))
      (refund (get amount investment))
    )
    ;; Verify campaign failed and deadline passed
    (asserts! (> block-height (get deadline campaign)) ERR-DEADLINE-NOT-REACHED)
    (asserts! (not (get goal-reached campaign)) ERR-GOAL-NOT-REACHED)
    (asserts! (not (get claimed investment)) ERR-ALREADY-WITHDRAWN)
    
    ;; Transfer refund to investor
    (try! (as-contract (stx-transfer? refund tx-sender tx-sender)))
    
    ;; Mark as refunded
    (map-set investments {investor: tx-sender, campaign-id: id}
      (merge investment {claimed: true})
    )
    
    ;; Reduce campaign total
    (map-set project-campaigns id
      (merge campaign {amount-raised: (- (get amount-raised campaign) refund)})
    )
    
    (ok refund)
  )
)

;; Platform owner withdraws collected fees
(define-public (withdraw-platform-fees (amount uint))
  (begin
    ;; Verify authorization
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (<= amount (var-get total-fees-collected)) ERR-INSUFFICIENT-FUNDS)
    (asserts! (> amount u0) ERR-ZERO-AMOUNT)
    
    ;; Transfer fees to owner
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    
    ;; Update fee balance
    (var-set total-fees-collected (- (var-get total-fees-collected) amount))
    
    (ok amount)
  )
)

;; Emergency function to close problematic campaign
(define-public (close-campaign (id uint))
  (let 
    (
      (campaign (try! (get-campaign-safe id)))
    )
    ;; Verify admin authorization
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active campaign) ERR-CAMPAIGN-CLOSED)
    
    ;; Deactivate campaign
    (map-set project-campaigns id
      (merge campaign {is-active: false})
    )
    
    (ok true)
  )
)