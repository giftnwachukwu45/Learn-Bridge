;; EduConnect - Decentralized Educational Services Marketplace Contract
;; A blockchain-based platform that enables direct connections between educators and learners
;; Core features: Secure escrow payments, session lifecycle management, bilateral rating system, and administrative dispute resolution

;; Authorization and validation error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-TUTOR-NOT-FOUND (err u101))
(define-constant ERR-STUDENT-NOT-FOUND (err u102))
(define-constant ERR-SESSION-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-SESSION-ALREADY-EXISTS (err u106))
(define-constant ERR-INVALID-STATUS (err u107))
(define-constant ERR-PAYMENT-ALREADY-PROCESSED (err u108))
(define-constant ERR-RATING-OUT-OF-RANGE (err u109))
(define-constant ERR-CANNOT-RATE-SELF (err u110))
(define-constant ERR-SESSION-NOT-COMPLETED (err u111))
(define-constant ERR-DISPUTE-ALREADY-EXISTS (err u112))
(define-constant ERR-INVALID-TIME-SLOT (err u113))
(define-constant ERR-TUTOR-NOT-AVAILABLE (err u114))
(define-constant ERR-ALREADY-REGISTERED (err u115))
(define-constant ERR-INVALID-INPUT (err u116))

;; Contract administrator principal
(define-constant contract-administrator tx-sender)

;; Platform revenue configuration - 2% commission on all transactions
(define-constant commission-rate-basis-points u200)
(define-constant basis-points-denominator u10000)

;; Session state machine constants
(define-constant STATUS-AWAITING-CONFIRMATION u0)
(define-constant STATUS-CONFIRMED-BY-TUTOR u1)
(define-constant STATUS-ACTIVELY-IN-SESSION u2)
(define-constant STATUS-SUCCESSFULLY-COMPLETED u3)
(define-constant STATUS-CANCELLED-BY-PARTY u4)
(define-constant STATUS-UNDER-DISPUTE-REVIEW u5)

;; Rating system constraints
(define-constant RATING-MINIMUM-VALUE u1)
(define-constant RATING-MAXIMUM-VALUE u5)

;; Input validation boundaries for text fields
(define-constant NAME-MIN-LENGTH u1)
(define-constant NAME-MAX-LENGTH u50)
(define-constant SUBJECT-MIN-LENGTH u1)
(define-constant SUBJECT-MAX-LENGTH u30)
(define-constant REASON-MIN-LENGTH u10)
(define-constant REASON-MAX-LENGTH u200)
(define-constant RESOLUTION-MIN-LENGTH u10)
(define-constant RESOLUTION-MAX-LENGTH u200)

;; Educator profile registry mapping educator principals to their professional information
(define-map educator-registry
    principal
    {
        public-display-name: (string-ascii 50),
        expertise-areas: (list 10 (string-ascii 30)),
        hourly-rate-microstx: uint,
        aggregate-rating-score: uint,
        total-ratings-received: uint,
        lifetime-revenue-earned: uint,
        currently-accepting-students: bool,
        profile-created-at-block: uint
    }
)

;; Learner profile registry mapping student principals to their learning history
(define-map learner-registry
    principal
    {
        public-display-name: (string-ascii 50),
        total-sessions-completed: uint,
        lifetime-amount-spent: uint,
        profile-created-at-block: uint
    }
)

;; Educational session records indexed by unique session identifier
(define-map educational-session-ledger
    uint
    {
        session-identifier: uint,
        educator-principal: principal,
        learner-principal: principal,
        subject-matter: (string-ascii 30),
        scheduled-start-block-height: uint,
        duration-in-hours: uint,
        rate-per-hour-microstx: uint,
        total-session-cost-microstx: uint,
        lifecycle-status: uint,
        created-at-block-height: uint,
        completed-at-block-height: (optional uint)
    }
)

;; Bilateral feedback records for post-session reviews
(define-map bilateral-feedback-ledger
    uint
    {
        educator-rating-of-learner: (optional uint),
        learner-rating-of-educator: (optional uint),
        educator-written-comments: (optional (string-ascii 200)),
        learner-written-comments: (optional (string-ascii 200))
    }
)

;; Dispute case management for conflict resolution
(define-map dispute-case-ledger
    uint
    {
        related-session-identifier: uint,
        filing-party-principal: principal,
        dispute-rationale: (string-ascii 200),
        resolution-status: uint,
        resolved-at-block-height: (optional uint),
        administrator-resolution-notes: (optional (string-ascii 200))
    }
)

;; Escrow account management for secure payment holding
(define-map escrow-account-ledger
    uint
    {
        held-amount-microstx: uint,
        deposit-received-flag: bool,
        release-processed-flag: bool
    }
)

;; Auto-incrementing session identifier counter
(define-data-var session-id-counter uint u0)

;; Auto-incrementing dispute case identifier counter
(define-data-var dispute-id-counter uint u0)

;; Accumulated platform commission revenue
(define-data-var total-platform-revenue uint u0)

;; Validates that input string length falls within specified boundaries
(define-private (is-string-length-valid (input-text (string-ascii 200)) (minimum-length uint) (maximum-length uint))
    (let ((actual-length (len input-text)))
        (and (>= actual-length minimum-length) (<= actual-length maximum-length))
    )
)

;; Validates display name conforms to platform requirements
(define-private (is-display-name-valid (name-text (string-ascii 50)))
    (is-string-length-valid name-text NAME-MIN-LENGTH NAME-MAX-LENGTH)
)

;; Validates subject matter description conforms to platform requirements
(define-private (is-subject-matter-valid (subject-text (string-ascii 30)))
    (is-string-length-valid subject-text SUBJECT-MIN-LENGTH SUBJECT-MAX-LENGTH)
)

;; Validates complete list of expertise areas for educator registration
(define-private (is-expertise-list-valid (expertise-list (list 10 (string-ascii 30))))
    (let ((list-size (len expertise-list)))
        (and 
            (> list-size u0)
            (<= list-size u10)
            (fold check-individual-expertise-validity expertise-list true)
        )
    )
)

;; Helper function to validate individual expertise area within list
(define-private (check-individual-expertise-validity (expertise-item (string-ascii 30)) (accumulator-valid bool))
    (and accumulator-valid (is-subject-matter-valid expertise-item))
)

;; Validates dispute explanation meets minimum documentation requirements
(define-private (is-dispute-rationale-valid (rationale-text (string-ascii 200)))
    (is-string-length-valid rationale-text REASON-MIN-LENGTH REASON-MAX-LENGTH)
)

;; Validates administrative resolution notes meet documentation standards
(define-private (is-resolution-notes-valid (notes-text (string-ascii 200)))
    (is-string-length-valid notes-text RESOLUTION-MIN-LENGTH RESOLUTION-MAX-LENGTH)
)

;; Public function to register new educator profile with credentials and pricing
(define-public (register-educator-profile (display-name (string-ascii 50)) (expertise-list (list 10 (string-ascii 30))) (hourly-rate uint))
    (begin
        (asserts! (is-display-name-valid display-name) ERR-INVALID-INPUT)
        (asserts! (is-expertise-list-valid expertise-list) ERR-INVALID-INPUT)
        (asserts! (> hourly-rate u0) ERR-INVALID-AMOUNT)
        (asserts! (is-none (map-get? educator-registry tx-sender)) ERR-ALREADY-REGISTERED)
        
        (map-set educator-registry tx-sender {
            public-display-name: display-name,
            expertise-areas: expertise-list,
            hourly-rate-microstx: hourly-rate,
            aggregate-rating-score: u0,
            total-ratings-received: u0,
            lifetime-revenue-earned: u0,
            currently-accepting-students: true,
            profile-created-at-block: block-height
        })
        
        (ok true)
    )
)

;; Public function to register new learner profile for booking sessions
(define-public (register-learner-profile (display-name (string-ascii 50)))
    (begin
        (asserts! (is-display-name-valid display-name) ERR-INVALID-INPUT)
        (asserts! (is-none (map-get? learner-registry tx-sender)) ERR-ALREADY-REGISTERED)
        
        (map-set learner-registry tx-sender {
            public-display-name: display-name,
            total-sessions-completed: u0,
            lifetime-amount-spent: u0,
            profile-created-at-block: block-height
        })
        
        (ok true)
    )
)

;; Public function to create and fund new educational session with specified educator
(define-public (book-educational-session (educator-address principal) (subject-matter (string-ascii 30)) (start-block uint) (hours uint))
    (let (
        (next-session-id (+ (var-get session-id-counter) u1))
        (educator-profile (unwrap! (map-get? educator-registry educator-address) ERR-TUTOR-NOT-FOUND))
        (learner-profile (unwrap! (map-get? learner-registry tx-sender) ERR-STUDENT-NOT-FOUND))
        (base-cost (* (get hourly-rate-microstx educator-profile) hours))
        (platform-commission (/ (* base-cost commission-rate-basis-points) basis-points-denominator))
        (total-payment (+ base-cost platform-commission))
    )
        (asserts! (is-subject-matter-valid subject-matter) ERR-INVALID-INPUT)
        (asserts! (> hours u0) ERR-INVALID-AMOUNT)
        (asserts! (> start-block block-height) ERR-INVALID-TIME-SLOT)
        (asserts! (get currently-accepting-students educator-profile) ERR-TUTOR-NOT-AVAILABLE)
        
        (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
        
        (map-set educational-session-ledger next-session-id {
            session-identifier: next-session-id,
            educator-principal: educator-address,
            learner-principal: tx-sender,
            subject-matter: subject-matter,
            scheduled-start-block-height: start-block,
            duration-in-hours: hours,
            rate-per-hour-microstx: (get hourly-rate-microstx educator-profile),
            total-session-cost-microstx: base-cost,
            lifecycle-status: STATUS-AWAITING-CONFIRMATION,
            created-at-block-height: block-height,
            completed-at-block-height: none
        })
        
        (map-set escrow-account-ledger next-session-id {
            held-amount-microstx: total-payment,
            deposit-received-flag: true,
            release-processed-flag: false
        })
        
        (var-set session-id-counter next-session-id)
        
        (ok next-session-id)
    )
)

;; Public function allowing educator to confirm and accept pending session request
(define-public (confirm-session-booking (session-id uint))
    (let (
        (session-record (unwrap! (map-get? educational-session-ledger session-id) ERR-SESSION-NOT-FOUND))
    )
        (asserts! (is-eq (get educator-principal session-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get lifecycle-status session-record) STATUS-AWAITING-CONFIRMATION) ERR-INVALID-STATUS)
        
        (map-set educational-session-ledger session-id
            (merge session-record { lifecycle-status: STATUS-CONFIRMED-BY-TUTOR })
        )
        
        (ok true)
    )
)

;; Public function to mark confirmed session as actively in progress
(define-public (start-active-session (session-id uint))
    (let (
        (session-record (unwrap! (map-get? educational-session-ledger session-id) ERR-SESSION-NOT-FOUND))
    )
        (asserts! (is-eq (get educator-principal session-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get lifecycle-status session-record) STATUS-CONFIRMED-BY-TUTOR) ERR-INVALID-STATUS)
        
        (map-set educational-session-ledger session-id
            (merge session-record { lifecycle-status: STATUS-ACTIVELY-IN-SESSION })
        )
        
        (ok true)
    )
)

;; Public function to mark active session as successfully completed
(define-public (complete-active-session (session-id uint))
    (let (
        (session-record (unwrap! (map-get? educational-session-ledger session-id) ERR-SESSION-NOT-FOUND))
    )
        (asserts! (is-eq (get educator-principal session-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get lifecycle-status session-record) STATUS-ACTIVELY-IN-SESSION) ERR-INVALID-STATUS)
        
        (map-set educational-session-ledger session-id
            (merge session-record { 
                lifecycle-status: STATUS-SUCCESSFULLY-COMPLETED,
                completed-at-block-height: (some block-height)
            })
        )
        
        (ok true)
    )
)

;; Public function to release escrowed funds and distribute payment to educator
(define-public (release-escrowed-payment (session-id uint))
    (let (
        (session-record (unwrap! (map-get? educational-session-ledger session-id) ERR-SESSION-NOT-FOUND))
        (escrow-record (unwrap! (map-get? escrow-account-ledger session-id) ERR-SESSION-NOT-FOUND))
        (educator-profile (unwrap! (map-get? educator-registry (get educator-principal session-record)) ERR-TUTOR-NOT-FOUND))
        (learner-profile (unwrap! (map-get? learner-registry (get learner-principal session-record)) ERR-STUDENT-NOT-FOUND))
        (platform-commission (/ (* (get total-session-cost-microstx session-record) commission-rate-basis-points) basis-points-denominator))
        (educator-payment (get total-session-cost-microstx session-record))
    )
        (asserts! (is-eq (get lifecycle-status session-record) STATUS-SUCCESSFULLY-COMPLETED) ERR-SESSION-NOT-COMPLETED)
        (asserts! (not (get release-processed-flag escrow-record)) ERR-PAYMENT-ALREADY-PROCESSED)
        
        (try! (as-contract (stx-transfer? educator-payment tx-sender (get educator-principal session-record))))
        
        (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-commission))
        
        (map-set escrow-account-ledger session-id
            (merge escrow-record { release-processed-flag: true })
        )
        
        (map-set educator-registry (get educator-principal session-record)
            (merge educator-profile { 
                lifetime-revenue-earned: (+ (get lifetime-revenue-earned educator-profile) educator-payment)
            })
        )
        
        (map-set learner-registry (get learner-principal session-record)
            (merge learner-profile { 
                lifetime-amount-spent: (+ (get lifetime-amount-spent learner-profile) (get total-session-cost-microstx session-record)),
                total-sessions-completed: (+ (get total-sessions-completed learner-profile) u1)
            })
        )
        
        (ok true)
    )
)