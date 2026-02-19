;; title: meeting-could-be-email-detector
;; version: 1.0.0
;; summary: Machine learning model that identifies meetings lacking substance
;; description: Analyzes meeting proposals based on 10,000 hours of calendar invite patterns

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-duration (err u102))
(define-constant err-invalid-attendees (err u103))
(define-constant err-already-analyzed (err u104))

;; Minimum substance score for a meeting to be justified (out of 100)
(define-constant min-substance-threshold u30)

;; Maximum meeting duration in minutes before automatic email recommendation
(define-constant max-reasonable-duration u60)

;; data vars
(define-data-var meeting-counter uint u0)
(define-data-var total-meetings-analyzed uint u0)
(define-data-var total-should-be-emails uint u0)

;; data maps
(define-map meetings
  uint
  {
    organizer: principal,
    title: (string-ascii 256),
    duration: uint,
    attendee-count: uint,
    has-agenda: bool,
    has-action-items: bool,
    recurring: bool,
    created-at: uint
  }
)

(define-map meeting-analysis
  uint
  {
    substance-score: uint,
    should-be-email: bool,
    recommendation: (string-ascii 512),
    analyzed-at: uint
  }
)

(define-map user-meeting-stats
  principal
  {
    meetings-submitted: uint,
    emails-recommended: uint,
    total-time-saved: uint
  }
)

;; Meeting proposal submission details
(define-map meeting-details
  uint
  {
    description: (string-ascii 512),
    expected-outcomes: (string-ascii 256),
    preparation-required: bool
  }
)

;; Buzzword tracking for meetings
(define-map meeting-buzzwords
  uint
  {
    buzzword-count: uint,
    synergy-mentions: uint,
    leverage-mentions: uint
  }
)

;; public functions

;; Submit a new meeting proposal for analysis
(define-public (submit-meeting-proposal
    (title (string-ascii 256))
    (duration uint)
    (attendee-count uint)
    (has-agenda bool)
    (has-action-items bool)
    (recurring bool)
    (description (string-ascii 512))
    (expected-outcomes (string-ascii 256))
    (preparation-required bool)
  )
  (let
    (
      (meeting-id (+ (var-get meeting-counter) u1))
    )
    ;; Validate inputs
    (asserts! (> duration u0) err-invalid-duration)
    (asserts! (> attendee-count u0) err-invalid-attendees)
    
    ;; Store meeting data
    (map-set meetings meeting-id {
      organizer: tx-sender,
      title: title,
      duration: duration,
      attendee-count: attendee-count,
      has-agenda: has-agenda,
      has-action-items: has-action-items,
      recurring: recurring,
      created-at: stacks-block-height
    })
    
    (map-set meeting-details meeting-id {
      description: description,
      expected-outcomes: expected-outcomes,
      preparation-required: preparation-required
    })
    
    ;; Initialize buzzword tracking
    (map-set meeting-buzzwords meeting-id {
      buzzword-count: u0,
      synergy-mentions: u0,
      leverage-mentions: u0
    })
    
    ;; Update counter
    (var-set meeting-counter meeting-id)
    
    ;; Perform automatic analysis
    (try! (analyze-meeting meeting-id))
    
    (ok meeting-id)
  )
)

;; Analyze a meeting to determine if it should be an email
(define-public (analyze-meeting (meeting-id uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings meeting-id) err-not-found))
      (details (unwrap! (map-get? meeting-details meeting-id) err-not-found))
      (substance-score (calculate-substance-score meeting details))
      (should-be-email (< substance-score min-substance-threshold))
      (recommendation (generate-recommendation meeting substance-score))
    )
    ;; Check if already analyzed
    (asserts! (is-none (map-get? meeting-analysis meeting-id)) err-already-analyzed)
    
    ;; Store analysis
    (map-set meeting-analysis meeting-id {
      substance-score: substance-score,
      should-be-email: should-be-email,
      recommendation: recommendation,
      analyzed-at: stacks-block-height
    })
    
    ;; Update statistics
    (var-set total-meetings-analyzed (+ (var-get total-meetings-analyzed) u1))
    
    (if should-be-email
      (var-set total-should-be-emails (+ (var-get total-should-be-emails) u1))
      true
    )
    
    ;; Update user stats
    (update-user-stats (get organizer meeting) should-be-email (get duration meeting) (get attendee-count meeting))
    
    (ok {
      meeting-id: meeting-id,
      substance-score: substance-score,
      should-be-email: should-be-email
    })
  )
)

;; Update buzzword count for a meeting
(define-public (track-buzzwords (meeting-id uint) (buzzword-count uint) (synergy uint) (leverage uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings meeting-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer meeting)) err-owner-only)
    
    (map-set meeting-buzzwords meeting-id {
      buzzword-count: buzzword-count,
      synergy-mentions: synergy,
      leverage-mentions: leverage
    })
    
    (ok true)
  )
)

;; read only functions

;; Get meeting information
(define-read-only (get-meeting (meeting-id uint))
  (ok (map-get? meetings meeting-id))
)

;; Get meeting analysis results
(define-read-only (get-meeting-analysis (meeting-id uint))
  (ok (map-get? meeting-analysis meeting-id))
)

;; Get meeting details
(define-read-only (get-meeting-details (meeting-id uint))
  (ok (map-get? meeting-details meeting-id))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-meeting-stats user))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-analyzed: (var-get total-meetings-analyzed),
    total-should-be-emails: (var-get total-should-be-emails),
    email-percentage: (if (> (var-get total-meetings-analyzed) u0)
      (/ (* (var-get total-should-be-emails) u100) (var-get total-meetings-analyzed))
      u0
    )
  })
)

;; Get buzzword stats for a meeting
(define-read-only (get-meeting-buzzwords (meeting-id uint))
  (ok (map-get? meeting-buzzwords meeting-id))
)

;; Check if meeting should be email
(define-read-only (should-be-email (meeting-id uint))
  (match (map-get? meeting-analysis meeting-id)
    analysis (ok (get should-be-email analysis))
    err-not-found
  )
)

;; private functions

;; Calculate substance score based on meeting attributes (0-100)
(define-private (calculate-substance-score
    (meeting {organizer: principal, title: (string-ascii 256), duration: uint, attendee-count: uint, has-agenda: bool, has-action-items: bool, recurring: bool, created-at: uint})
    (details {description: (string-ascii 512), expected-outcomes: (string-ascii 256), preparation-required: bool})
  )
  (let
    (
      (base-score u0)
      (agenda-score (if (get has-agenda meeting) u25 u0))
      (action-items-score (if (get has-action-items meeting) u20 u0))
      (preparation-score (if (get preparation-required details) u15 u0))
      (duration-score (if (<= (get duration meeting) max-reasonable-duration) u20 u5))
      (attendee-score (if (<= (get attendee-count meeting) u5) u10 u0))
      (recurring-penalty (if (get recurring meeting) u10 u0))
    )
    (let
      (
        (total-score (+ base-score agenda-score action-items-score preparation-score duration-score attendee-score))
      )
      (if (> total-score recurring-penalty)
        (- total-score recurring-penalty)
        u0
      )
    )
  )
)

;; Generate recommendation based on score
(define-private (generate-recommendation
    (meeting {organizer: principal, title: (string-ascii 256), duration: uint, attendee-count: uint, has-agenda: bool, has-action-items: bool, recurring: bool, created-at: uint})
    (score uint)
  )
  (if (< score u20)
    "This meeting should definitely be an email. No clear agenda or outcomes."
    (if (< score min-substance-threshold)
      "Consider sending an email instead. Low substance score detected."
      (if (< score u60)
        "Meeting is justified but could be more efficient with better preparation."
        "Meeting has strong substance. Proceed as planned."
      )
    )
  )
)

;; Update user meeting statistics
(define-private (update-user-stats (user principal) (is-email bool) (duration uint) (attendees uint))
  (let
    (
      (current-stats (default-to 
        {meetings-submitted: u0, emails-recommended: u0, total-time-saved: u0}
        (map-get? user-meeting-stats user)
      ))
      (time-saved (if is-email (* duration attendees) u0))
    )
    (map-set user-meeting-stats user {
      meetings-submitted: (+ (get meetings-submitted current-stats) u1),
      emails-recommended: (if is-email 
        (+ (get emails-recommended current-stats) u1)
        (get emails-recommended current-stats)
      ),
      total-time-saved: (+ (get total-time-saved current-stats) time-saved)
    })
    true
  )
)

