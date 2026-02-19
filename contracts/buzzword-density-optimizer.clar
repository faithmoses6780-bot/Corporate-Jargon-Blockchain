;; title: buzzword-density-optimizer
;; version: 1.0.0
;; summary: Real-time analysis ensuring minimum buzzword density in communications
;; description: Maintains corporate communication standards with minimum 3 meaningless business terms

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-text-too-short (err u102))
(define-constant err-already-analyzed (err u103))
(define-constant err-invalid-category (err u104))

;; Minimum buzzword density required (buzzwords per 100 words)
(define-constant min-buzzword-density u3)

;; Compliance threshold percentage
(define-constant compliance-threshold u70)

;; Maximum text length for analysis
(define-constant max-text-length u1024)

;; data vars
(define-data-var text-counter uint u0)
(define-data-var total-texts-analyzed uint u0)
(define-data-var total-compliant-texts uint u0)
(define-data-var total-buzzwords-detected uint u0)

;; data maps

;; Store analyzed text metadata
(define-map analyzed-texts
  uint
  {
    submitter: principal,
    word-count: uint,
    buzzword-count: uint,
    density-score: uint,
    is-compliant: bool,
    category: (string-ascii 64),
    submitted-at: uint
  }
)

;; Store text analysis results
(define-map text-analysis
  uint
  {
    synergy-count: uint,
    leverage-count: uint,
    paradigm-count: uint,
    optimize-count: uint,
    actionable-count: uint,
    strategic-count: uint,
    holistic-count: uint,
    dynamic-count: uint,
    analyzed-at: uint
  }
)

;; Store optimization suggestions
(define-map optimization-suggestions
  uint
  {
    suggestion: (string-ascii 512),
    recommended-buzzwords: (string-ascii 256),
    compliance-gap: uint
  }
)

;; User compliance tracking
(define-map user-compliance-stats
  principal
  {
    texts-submitted: uint,
    compliant-submissions: uint,
    total-buzzwords-used: uint,
    compliance-rate: uint
  }
)

;; Buzzword trend tracking by category
(define-map category-trends
  (string-ascii 64)
  {
    total-submissions: uint,
    average-density: uint,
    most-used-buzzword: (string-ascii 64),
    compliance-rate: uint
  }
)

;; Global buzzword leaderboard
(define-map buzzword-usage
  (string-ascii 64)
  {
    total-occurrences: uint,
    last-seen: uint
  }
)

;; public functions

;; Submit text for buzzword density analysis
(define-public (analyze-text
    (word-count uint)
    (category (string-ascii 64))
  )
  (let
    (
      (text-id (+ (var-get text-counter) u1))
      (buzzword-count u0)
    )
    ;; Validate inputs
    (asserts! (> word-count u0) err-text-too-short)
    
    ;; Initialize text metadata
    (map-set analyzed-texts text-id {
      submitter: tx-sender,
      word-count: word-count,
      buzzword-count: buzzword-count,
      density-score: u0,
      is-compliant: false,
      category: category,
      submitted-at: stacks-block-height
    })
    
    ;; Update counter
    (var-set text-counter text-id)
    
    (ok text-id)
  )
)

;; Record detailed buzzword analysis
(define-public (record-buzzword-analysis
    (text-id uint)
    (synergy uint)
    (leverage uint)
    (paradigm uint)
    (optimize uint)
    (actionable uint)
    (strategic uint)
    (holistic uint)
    (dynamic uint)
  )
  (let
    (
      (text-data (unwrap! (map-get? analyzed-texts text-id) err-not-found))
      (total-buzzwords (+ synergy (+ leverage (+ paradigm (+ optimize (+ actionable (+ strategic (+ holistic dynamic))))))))
      (density-score (/ (* total-buzzwords u100) (get word-count text-data)))
      (is-compliant (>= density-score min-buzzword-density))
    )
    ;; Verify sender is the original submitter
    (asserts! (is-eq tx-sender (get submitter text-data)) err-owner-only)
    
    ;; Store analysis
    (map-set text-analysis text-id {
      synergy-count: synergy,
      leverage-count: leverage,
      paradigm-count: paradigm,
      optimize-count: optimize,
      actionable-count: actionable,
      strategic-count: strategic,
      holistic-count: holistic,
      dynamic-count: dynamic,
      analyzed-at: stacks-block-height
    })
    
    ;; Update text metadata
    (map-set analyzed-texts text-id (merge text-data {
      buzzword-count: total-buzzwords,
      density-score: density-score,
      is-compliant: is-compliant
    }))
    
    ;; Generate optimization suggestions if not compliant
    (if (not is-compliant)
      (begin
        (try! (generate-optimization-suggestions text-id total-buzzwords density-score))
        true
      )
      true
    )
    
    ;; Update statistics
    (var-set total-texts-analyzed (+ (var-get total-texts-analyzed) u1))
    (var-set total-buzzwords-detected (+ (var-get total-buzzwords-detected) total-buzzwords))
    
    (if is-compliant
      (var-set total-compliant-texts (+ (var-get total-compliant-texts) u1))
      true
    )
    
    ;; Update user stats
    (update-user-compliance-stats (get submitter text-data) is-compliant total-buzzwords)
    
    ;; Update category trends
    (update-category-trends (get category text-data) density-score is-compliant)
    
    ;; Update buzzword usage tracking
    (track-individual-buzzwords synergy leverage paradigm optimize actionable strategic holistic dynamic)
    
    (ok {
      text-id: text-id,
      buzzword-count: total-buzzwords,
      density-score: density-score,
      is-compliant: is-compliant
    })
  )
)

;; Generate optimization suggestions for non-compliant text
(define-public (generate-optimization-suggestions (text-id uint) (current-buzzwords uint) (current-density uint))
  (let
    (
      (text-data (unwrap! (map-get? analyzed-texts text-id) err-not-found))
      (compliance-gap (if (> min-buzzword-density current-density)
        (- min-buzzword-density current-density)
        u0
      ))
      (suggestion (generate-suggestion-text compliance-gap))
      (recommended (get-recommended-buzzwords))
    )
    (map-set optimization-suggestions text-id {
      suggestion: suggestion,
      recommended-buzzwords: recommended,
      compliance-gap: compliance-gap
    })
    
    (ok true)
  )
)

;; read only functions

;; Get text analysis data
(define-read-only (get-text-analysis (text-id uint))
  (ok (map-get? analyzed-texts text-id))
)

;; Get detailed buzzword breakdown
(define-read-only (get-buzzword-breakdown (text-id uint))
  (ok (map-get? text-analysis text-id))
)

;; Get optimization suggestions
(define-read-only (get-optimization-suggestions (text-id uint))
  (ok (map-get? optimization-suggestions text-id))
)

;; Get user compliance statistics
(define-read-only (get-user-compliance (user principal))
  (ok (map-get? user-compliance-stats user))
)

;; Get category trends
(define-read-only (get-category-trends (category (string-ascii 64)))
  (ok (map-get? category-trends category))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-analyzed: (var-get total-texts-analyzed),
    total-compliant: (var-get total-compliant-texts),
    total-buzzwords: (var-get total-buzzwords-detected),
    compliance-rate: (if (> (var-get total-texts-analyzed) u0)
      (/ (* (var-get total-compliant-texts) u100) (var-get total-texts-analyzed))
      u0
    ),
    average-buzzwords: (if (> (var-get total-texts-analyzed) u0)
      (/ (var-get total-buzzwords-detected) (var-get total-texts-analyzed))
      u0
    )
  })
)

;; Check if text is compliant
(define-read-only (check-compliance (text-id uint))
  (match (map-get? analyzed-texts text-id)
    text-data (ok (get is-compliant text-data))
    err-not-found
  )
)

;; Get buzzword usage statistics
(define-read-only (get-buzzword-usage (buzzword (string-ascii 64)))
  (ok (map-get? buzzword-usage buzzword))
)

;; private functions

;; Generate suggestion text based on compliance gap
(define-private (generate-suggestion-text (gap uint))
  (if (> gap u5)
    "Critical: Buzzword density far below minimum. Inject synergy, leverage, and paradigm shifts."
    (if (> gap u2)
      "Moderate: Increase use of actionable insights and strategic initiatives."
      "Minor: Consider adding holistic or dynamic terminology to meet standards."
    )
  )
)

;; Get recommended buzzwords for optimization
(define-private (get-recommended-buzzwords)
  "synergy, leverage, paradigm, optimize, actionable, strategic, holistic, dynamic"
)

;; Update user compliance statistics
(define-private (update-user-compliance-stats (user principal) (is-compliant bool) (buzzwords uint))
  (let
    (
      (current-stats (default-to
        {texts-submitted: u0, compliant-submissions: u0, total-buzzwords-used: u0, compliance-rate: u0}
        (map-get? user-compliance-stats user)
      ))
      (new-submissions (+ (get texts-submitted current-stats) u1))
      (new-compliant (if is-compliant
        (+ (get compliant-submissions current-stats) u1)
        (get compliant-submissions current-stats)
      ))
      (new-total-buzzwords (+ (get total-buzzwords-used current-stats) buzzwords))
      (new-rate (/ (* new-compliant u100) new-submissions))
    )
    (map-set user-compliance-stats user {
      texts-submitted: new-submissions,
      compliant-submissions: new-compliant,
      total-buzzwords-used: new-total-buzzwords,
      compliance-rate: new-rate
    })
    true
  )
)

;; Update category trends
(define-private (update-category-trends (category (string-ascii 64)) (density uint) (is-compliant bool))
  (let
    (
      (current-trends (default-to
        {total-submissions: u0, average-density: u0, most-used-buzzword: "synergy", compliance-rate: u0}
        (map-get? category-trends category)
      ))
      (new-submissions (+ (get total-submissions current-trends) u1))
      (new-average (/ (+ (* (get average-density current-trends) (get total-submissions current-trends)) density) new-submissions))
      (compliant-count (if is-compliant
        (+ (/ (* (get compliance-rate current-trends) (get total-submissions current-trends)) u100) u1)
        (/ (* (get compliance-rate current-trends) (get total-submissions current-trends)) u100)
      ))
      (new-compliance-rate (/ (* compliant-count u100) new-submissions))
    )
    (map-set category-trends category {
      total-submissions: new-submissions,
      average-density: new-average,
      most-used-buzzword: (get most-used-buzzword current-trends),
      compliance-rate: new-compliance-rate
    })
    true
  )
)

;; Track individual buzzword usage
(define-private (track-individual-buzzwords
    (synergy uint)
    (leverage uint)
    (paradigm uint)
    (optimize uint)
    (actionable uint)
    (strategic uint)
    (holistic uint)
    (dynamic uint)
  )
  (begin
    (if (> synergy u0) (update-buzzword-count "synergy" synergy) true)
    (if (> leverage u0) (update-buzzword-count "leverage" leverage) true)
    (if (> paradigm u0) (update-buzzword-count "paradigm" paradigm) true)
    (if (> optimize u0) (update-buzzword-count "optimize" optimize) true)
    (if (> actionable u0) (update-buzzword-count "actionable" actionable) true)
    (if (> strategic u0) (update-buzzword-count "strategic" strategic) true)
    (if (> holistic u0) (update-buzzword-count "holistic" holistic) true)
    (if (> dynamic u0) (update-buzzword-count "dynamic" dynamic) true)
    true
  )
)

;; Update individual buzzword count
(define-private (update-buzzword-count (buzzword (string-ascii 64)) (count uint))
  (let
    (
      (current-usage (default-to
        {total-occurrences: u0, last-seen: u0}
        (map-get? buzzword-usage buzzword)
      ))
    )
    (map-set buzzword-usage buzzword {
      total-occurrences: (+ (get total-occurrences current-usage) count),
      last-seen: stacks-block-height
    })
    true
  )
)

