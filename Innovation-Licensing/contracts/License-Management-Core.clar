;; Technology Transfer Automation
;; Comprehensive smart contract for managing technology transfers, licensing, and royalty payments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-EXISTS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u104))
(define-constant ERR-TRANSFER-FAILED (err u105))
(define-constant ERR-EXPIRED (err u106))
(define-constant ERR-INVALID-PARAMETERS (err u107))
(define-constant ERR-NOT-ACTIVE (err u108))
(define-constant ERR-ALREADY-LICENSED (err u109))
(define-constant ERR-INVALID-INPUT (err u110))

;; Technology status types
(define-constant STATUS-PENDING u0)
(define-constant STATUS-APPROVED u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-SUSPENDED u3)
(define-constant STATUS-COMPLETED u4)
(define-constant STATUS-REJECTED u5)

;; Data Variables
(define-data-var technology-nonce uint u0)
(define-data-var transfer-nonce uint u0)
(define-data-var license-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)

;; Data Maps
(define-map technologies
    uint
    {
        owner: principal,
        title: (string-ascii 256),
        description: (string-ascii 1024),
        category: (string-ascii 64),
        patent-number: (optional (string-ascii 128)),
        valuation: uint,
        royalty-percentage: uint,
        status: uint,
        created-at: uint,
        metadata-uri: (optional (string-ascii 256))
    }
)

(define-map transfer-requests
    uint
    {
        technology-id: uint,
        from-party: principal,
        to-party: principal,
        transfer-price: uint,
        royalty-terms: uint,
        expiry-block: uint,
        status: uint,
        initiated-at: uint,
        completed-at: (optional uint)
    }
)

(define-map licenses
    uint
    {
        technology-id: uint,
        licensor: principal,
        licensee: principal,
        license-type: (string-ascii 32),
        start-block: uint,
        end-block: uint,
        license-fee: uint,
        royalty-percentage: uint,
        status: uint,
        total-royalties-paid: uint
    }
)

(define-map technology-owners
    { technology-id: uint, owner: principal }
    { ownership-percentage: uint, acquired-at: uint }
)

(define-map licensee-technologies
    { licensee: principal, technology-id: uint }
    { license-id: uint, active: bool }
)

(define-map royalty-payments
    { technology-id: uint, payment-id: uint }
    {
        payer: principal,
        amount: uint,
        payment-block: uint,
        license-id: uint
    }
)

(define-map user-technology-count principal uint)
(define-map technology-transfer-count uint uint)
(define-map technology-license-count uint uint)
(define-map authorized-evaluators principal bool)

;; Private Functions
(define-private (is-technology-owner (technology-id uint) (user principal))
    (match (map-get? technologies technology-id)
        technology (is-eq (get owner technology) user)
        false
    )
)

(define-private (is-valid-status (status uint))
    (or 
        (is-eq status STATUS-PENDING)
        (is-eq status STATUS-APPROVED)
        (is-eq status STATUS-ACTIVE)
        (is-eq status STATUS-SUSPENDED)
        (is-eq status STATUS-COMPLETED)
        (is-eq status STATUS-REJECTED)
    )
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-private (calculate-royalty (amount uint) (percentage uint))
    (/ (* amount percentage) u10000)
)

(define-private (is-valid-principal (principal-to-check principal))
    (and
        (not (is-eq principal-to-check tx-sender))
        (not (is-eq principal-to-check (as-contract tx-sender)))
    )
)

;; Read-only Functions
(define-read-only (get-technology (technology-id uint))
    (map-get? technologies technology-id)
)

(define-read-only (get-transfer-request (transfer-id uint))
    (map-get? transfer-requests transfer-id)
)

(define-read-only (get-license (license-id uint))
    (map-get? licenses license-id)
)

(define-read-only (get-technology-count)
    (var-get technology-nonce)
)

(define-read-only (get-user-technology-count (user principal))
    (default-to u0 (map-get? user-technology-count user))
)

(define-read-only (is-authorized-evaluator (user principal))
    (default-to false (map-get? authorized-evaluators user))
)

(define-read-only (get-platform-fee-percentage)
    (var-get platform-fee-percentage)
)

(define-read-only (get-ownership-info (technology-id uint) (owner principal))
    (map-get? technology-owners { technology-id: technology-id, owner: owner })
)

(define-read-only (get-licensee-info (licensee principal) (technology-id uint))
    (map-get? licensee-technologies { licensee: licensee, technology-id: technology-id })
)

(define-read-only (calculate-transfer-cost (technology-id uint) (transfer-price uint))
    (let
        (
            (platform-fee (calculate-platform-fee transfer-price))
        )
        (ok {
            transfer-price: transfer-price,
            platform-fee: platform-fee,
            total-cost: (+ transfer-price platform-fee)
        })
    )
)

(define-read-only (get-current-block)
    stacks-block-height
)

;; Public Functions
(define-public (register-technology 
    (title (string-ascii 256))
    (description (string-ascii 1024))
    (category (string-ascii 64))
    (patent-number (optional (string-ascii 128)))
    (valuation uint)
    (royalty-percentage uint)
    (metadata-uri (optional (string-ascii 256)))
)
    (let
        (
            (new-id (+ (var-get technology-nonce) u1))
            (current-block stacks-block-height)
        )
        ;; Validate string inputs
        (asserts! (> (len title) u0) ERR-INVALID-INPUT)
        (asserts! (> (len description) u0) ERR-INVALID-INPUT)
        (asserts! (> (len category) u0) ERR-INVALID-INPUT)
        (asserts! (match patent-number
            pn (> (len pn) u0)
            true
        ) ERR-INVALID-INPUT)
        (asserts! (match metadata-uri
            uri (> (len uri) u0)
            true
        ) ERR-INVALID-INPUT)
        
        ;; Validate numeric inputs
        (asserts! (> valuation u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= royalty-percentage u10000) ERR-INVALID-PARAMETERS)
        
        (map-set technologies new-id {
            owner: tx-sender,
            title: title,
            description: description,
            category: category,
            patent-number: patent-number,
            valuation: valuation,
            royalty-percentage: royalty-percentage,
            status: STATUS-PENDING,
            created-at: current-block,
            metadata-uri: metadata-uri
        })
        
        (map-set technology-owners 
            { technology-id: new-id, owner: tx-sender }
            { ownership-percentage: u10000, acquired-at: current-block }
        )
        
        (map-set user-technology-count 
            tx-sender 
            (+ (default-to u0 (map-get? user-technology-count tx-sender)) u1)
        )
        
        (var-set technology-nonce new-id)
        (ok new-id)
    )
)

(define-public (update-technology-status (technology-id uint) (new-status uint))
    (let
        (
            (technology (unwrap! (map-get? technologies technology-id) ERR-NOT-FOUND))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get owner technology))) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
        
        (map-set technologies technology-id 
            (merge technology { status: new-status })
        )
        (ok true)
    )
)

(define-public (initiate-transfer-request
    (technology-id uint)
    (to-party principal)
    (transfer-price uint)
    (royalty-terms uint)
    (duration-blocks uint)
)
    (let
        (
            (technology (unwrap! (map-get? technologies technology-id) ERR-NOT-FOUND))
            (new-transfer-id (+ (var-get transfer-nonce) u1))
            (current-block stacks-block-height)
        )
        ;; Validate principal input
        (asserts! (is-valid-principal to-party) ERR-INVALID-INPUT)
        
        ;; Validate authorization and status
        (asserts! (is-technology-owner technology-id tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status technology) STATUS-ACTIVE) ERR-NOT-ACTIVE)
        
        ;; Validate numeric inputs
        (asserts! (> transfer-price u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= royalty-terms u10000) ERR-INVALID-PARAMETERS)
        (asserts! (> duration-blocks u0) ERR-INVALID-PARAMETERS)
        
        (map-set transfer-requests new-transfer-id {
            technology-id: technology-id,
            from-party: tx-sender,
            to-party: to-party,
            transfer-price: transfer-price,
            royalty-terms: royalty-terms,
            expiry-block: (+ current-block duration-blocks),
            status: STATUS-PENDING,
            initiated-at: current-block,
            completed-at: none
        })
        
        (var-set transfer-nonce new-transfer-id)
        (ok new-transfer-id)
    )
)

(define-public (accept-transfer-request (transfer-id uint))
    (let
        (
            (transfer (unwrap! (map-get? transfer-requests transfer-id) ERR-NOT-FOUND))
            (technology-id (get technology-id transfer))
            (technology (unwrap! (map-get? technologies technology-id) ERR-NOT-FOUND))
            (platform-fee (calculate-platform-fee (get transfer-price transfer)))
            (current-block stacks-block-height)
        )
        (asserts! (is-eq tx-sender (get to-party transfer)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status transfer) STATUS-PENDING) ERR-INVALID-STATUS)
        (asserts! (< current-block (get expiry-block transfer)) ERR-EXPIRED)
        
        ;; Transfer payment to seller
        (unwrap! (stx-transfer? (get transfer-price transfer) tx-sender (get from-party transfer)) ERR-TRANSFER-FAILED)
        
        ;; Transfer platform fee to contract owner
        (unwrap! (stx-transfer? platform-fee tx-sender contract-owner) ERR-TRANSFER-FAILED)
        
        ;; Update technology ownership
        (map-set technologies technology-id 
            (merge technology { owner: tx-sender })
        )
        
        ;; Update ownership records
        (map-delete technology-owners 
            { technology-id: technology-id, owner: (get from-party transfer) }
        )
        
        (map-set technology-owners 
            { technology-id: technology-id, owner: tx-sender }
            { ownership-percentage: u10000, acquired-at: current-block }
        )
        
        ;; Update transfer status
        (map-set transfer-requests transfer-id 
            (merge transfer { 
                status: STATUS-COMPLETED,
                completed-at: (some current-block)
            })
        )
        
        ;; Update counters
        (map-set user-technology-count 
            tx-sender 
            (+ (default-to u0 (map-get? user-technology-count tx-sender)) u1)
        )
        
        (map-set technology-transfer-count 
            technology-id 
            (+ (default-to u0 (map-get? technology-transfer-count technology-id)) u1)
        )
        
        (ok true)
    )
)

(define-public (create-license
    (technology-id uint)
    (licensee principal)
    (license-type (string-ascii 32))
    (duration-blocks uint)
    (license-fee uint)
    (royalty-percentage uint)
)
    (let
        (
            (technology (unwrap! (map-get? technologies technology-id) ERR-NOT-FOUND))
            (new-license-id (+ (var-get license-nonce) u1))
            (existing-license (map-get? licensee-technologies { licensee: licensee, technology-id: technology-id }))
            (current-block stacks-block-height)
            (validated-fee license-fee)
        )
        ;; Validate principal input
        (asserts! (is-valid-principal licensee) ERR-INVALID-INPUT)
        
        ;; Validate string input
        (asserts! (> (len license-type) u0) ERR-INVALID-INPUT)
        
        ;; Validate authorization and status
        (asserts! (is-technology-owner technology-id tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status technology) STATUS-ACTIVE) ERR-NOT-ACTIVE)
        (asserts! (is-none existing-license) ERR-ALREADY-LICENSED)
        
        ;; Validate numeric inputs
        (asserts! (>= validated-fee u0) ERR-INVALID-PARAMETERS)
        (asserts! (> duration-blocks u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= royalty-percentage u10000) ERR-INVALID-PARAMETERS)
        
        (map-set licenses new-license-id {
            technology-id: technology-id,
            licensor: tx-sender,
            licensee: licensee,
            license-type: license-type,
            start-block: current-block,
            end-block: (+ current-block duration-blocks),
            license-fee: validated-fee,
            royalty-percentage: royalty-percentage,
            status: STATUS-PENDING,
            total-royalties-paid: u0
        })
        
        (map-set licensee-technologies 
            { licensee: licensee, technology-id: technology-id }
            { license-id: new-license-id, active: false }
        )
        
        (var-set license-nonce new-license-id)
        (ok new-license-id)
    )
)

(define-public (activate-license (license-id uint))
    (let
        (
            (license (unwrap! (map-get? licenses license-id) ERR-NOT-FOUND))
            (platform-fee (calculate-platform-fee (get license-fee license)))
        )
        (asserts! (is-eq tx-sender (get licensee license)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status license) STATUS-PENDING) ERR-INVALID-STATUS)
        
        ;; Pay license fee
        (if (> (get license-fee license) u0)
            (begin
                (unwrap! (stx-transfer? (get license-fee license) tx-sender (get licensor license)) ERR-TRANSFER-FAILED)
                (unwrap! (stx-transfer? platform-fee tx-sender contract-owner) ERR-TRANSFER-FAILED)
            )
            true
        )
        
        ;; Activate license
        (map-set licenses license-id 
            (merge license { status: STATUS-ACTIVE })
        )
        
        (map-set licensee-technologies 
            { licensee: (get licensee license), technology-id: (get technology-id license) }
            { license-id: license-id, active: true }
        )
        
        (map-set technology-license-count 
            (get technology-id license)
            (+ (default-to u0 (map-get? technology-license-count (get technology-id license))) u1)
        )
        
        (ok true)
    )
)

(define-public (pay-royalty (license-id uint) (revenue-amount uint))
    (let
        (
            (license (unwrap! (map-get? licenses license-id) ERR-NOT-FOUND))
            (royalty-amount (calculate-royalty revenue-amount (get royalty-percentage license)))
            (payment-id (default-to u0 (map-get? technology-license-count (get technology-id license))))
            (current-block stacks-block-height)
        )
        (asserts! (is-eq tx-sender (get licensee license)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status license) STATUS-ACTIVE) ERR-NOT-ACTIVE)
        (asserts! (< current-block (get end-block license)) ERR-EXPIRED)
        (asserts! (> royalty-amount u0) ERR-INVALID-PARAMETERS)
        
        ;; Transfer royalty payment
        (unwrap! (stx-transfer? royalty-amount tx-sender (get licensor license)) ERR-TRANSFER-FAILED)
        
        ;; Record payment
        (map-set royalty-payments 
            { technology-id: (get technology-id license), payment-id: payment-id }
            {
                payer: tx-sender,
                amount: royalty-amount,
                payment-block: current-block,
                license-id: license-id
            }
        )
        
        ;; Update total royalties
        (map-set licenses license-id 
            (merge license { 
                total-royalties-paid: (+ (get total-royalties-paid license) royalty-amount)
            })
        )
        
        (ok royalty-amount)
    )
)

(define-public (terminate-license (license-id uint))
    (let
        (
            (license (unwrap! (map-get? licenses license-id) ERR-NOT-FOUND))
        )
        (asserts! (or 
            (is-eq tx-sender (get licensor license))
            (is-eq tx-sender (get licensee license))
        ) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status license) STATUS-ACTIVE) ERR-INVALID-STATUS)
        
        (map-set licenses license-id 
            (merge license { status: STATUS-COMPLETED })
        )
        
        (map-set licensee-technologies 
            { licensee: (get licensee license), technology-id: (get technology-id license) }
            { license-id: license-id, active: false }
        )
        
        (ok true)
    )
)

(define-public (add-authorized-evaluator (evaluator principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        ;; Validate principal input
        (asserts! (not (is-eq evaluator tx-sender)) ERR-INVALID-INPUT)
        (asserts! (not (is-eq evaluator (as-contract tx-sender))) ERR-INVALID-INPUT)
        
        (map-set authorized-evaluators evaluator true)
        (ok true)
    )
)

(define-public (remove-authorized-evaluator (evaluator principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        ;; Validate principal input
        (asserts! (not (is-eq evaluator tx-sender)) ERR-INVALID-INPUT)
        (asserts! (not (is-eq evaluator (as-contract tx-sender))) ERR-INVALID-INPUT)
        
        (map-delete authorized-evaluators evaluator)
        (ok true)
    )
)

(define-public (update-platform-fee (new-fee-percentage uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-fee-percentage u1000) ERR-INVALID-PARAMETERS) ;; Max 10%
        (var-set platform-fee-percentage new-fee-percentage)
        (ok true)
    )
)

(define-public (update-technology-valuation (technology-id uint) (new-valuation uint))
    (let
        (
            (technology (unwrap! (map-get? technologies technology-id) ERR-NOT-FOUND))
        )
        (asserts! (is-technology-owner technology-id tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> new-valuation u0) ERR-INVALID-PARAMETERS)
        
        (map-set technologies technology-id 
            (merge technology { valuation: new-valuation })
        )
        (ok true)
    )
)

(define-public (cancel-transfer-request (transfer-id uint))
    (let
        (
            (transfer (unwrap! (map-get? transfer-requests transfer-id) ERR-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get from-party transfer)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status transfer) STATUS-PENDING) ERR-INVALID-STATUS)
        
        (map-set transfer-requests transfer-id 
            (merge transfer { status: STATUS-REJECTED })
        )
        (ok true)
    )
)