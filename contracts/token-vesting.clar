;; Token Vesting Contract
;; A smart contract for managing token vesting schedules on Stacks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-not-vested (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-already-claimed (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-principal (err u107))
(define-constant err-invalid-amount (err u108))

;; Data Variables
(define-data-var token-name (string-ascii 32) "VestedToken")
(define-data-var token-symbol (string-ascii 10) "VEST")
(define-data-var token-decimals uint u6)

;; Data Maps
(define-map token-balances principal uint)
(define-map token-allowances {owner: principal, spender: principal} uint)

(define-map vesting-schedules
    principal
    {
        total-amount: uint,
        claimed-amount: uint,
        start-block: uint,
        cliff-block: uint,
        end-block: uint,
        revocable: bool,
        revoked: bool
    }
)

;; SIP-010 Token Trait Functions

(define-read-only (get-name)
    (ok (var-get token-name))
)

(define-read-only (get-symbol)
    (ok (var-get token-symbol))
)

(define-read-only (get-decimals)
    (ok (var-get token-decimals))
)

(define-read-only (get-balance (account principal))
    (ok (default-to u0 (map-get? token-balances account)))
)

(define-read-only (get-total-supply)
    (ok u0)
)

(define-read-only (get-token-uri)
    (ok none)
)

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) err-unauthorized)
        (asserts! (is-standard recipient) err-invalid-principal)
        (asserts! (> amount u0) err-invalid-amount)
        (try! (transfer-internal sender recipient amount))
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; Private Functions

(define-private (transfer-internal (sender principal) (recipient principal) (amount uint))
    (let
        (
            (sender-balance (default-to u0 (map-get? token-balances sender)))
            (recipient-balance (default-to u0 (map-get? token-balances recipient)))
        )
        (asserts! (>= sender-balance amount) err-not-found)
        (asserts! (is-standard recipient) err-invalid-principal)
        (map-set token-balances sender (- sender-balance amount))
        (map-set token-balances recipient (+ recipient-balance amount))
        (ok true)
    )
)

;; Vesting Functions

(define-public (create-vesting-schedule 
    (beneficiary principal)
    (total-amount uint)
    (start-block uint)
    (cliff-duration uint)
    (vesting-duration uint)
    (revocable bool)
)
    (let
        (
            (cliff-block-calc (+ start-block cliff-duration))
            (end-block-calc (+ start-block vesting-duration))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-standard beneficiary) err-invalid-principal)
        (asserts! (is-none (map-get? vesting-schedules beneficiary)) err-already-exists)
        (asserts! (> total-amount u0) err-invalid-params)
        (asserts! (> vesting-duration u0) err-invalid-params)
        (asserts! (<= cliff-duration vesting-duration) err-invalid-params)
        (asserts! (> start-block u0) err-invalid-params)
        (asserts! (> cliff-block-calc start-block) err-invalid-params)
        (asserts! (> end-block-calc cliff-block-calc) err-invalid-params)
        
        (map-set vesting-schedules beneficiary {
            total-amount: total-amount,
            claimed-amount: u0,
            start-block: start-block,
            cliff-block: cliff-block-calc,
            end-block: end-block-calc,
            revocable: revocable,
            revoked: false
        })
        
        (ok true)
    )
)

(define-read-only (get-vesting-schedule (beneficiary principal))
    (ok (map-get? vesting-schedules beneficiary))
)

(define-read-only (calculate-vested-amount (beneficiary principal))
    (let
        (
            (schedule (unwrap! (map-get? vesting-schedules beneficiary) err-not-found))
        )
        (if (get revoked schedule)
            (ok u0)
            (if (< block-height (get cliff-block schedule))
                (ok u0)
                (if (>= block-height (get end-block schedule))
                    (ok (get total-amount schedule))
                    (ok (/ (* (get total-amount schedule) 
                              (- block-height (get start-block schedule)))
                           (- (get end-block schedule) (get start-block schedule))))
                )
            )
        )
    )
)

(define-read-only (calculate-claimable-amount (beneficiary principal))
    (let
        (
            (schedule (unwrap! (map-get? vesting-schedules beneficiary) err-not-found))
            (vested (unwrap-panic (calculate-vested-amount beneficiary)))
        )
        (ok (- vested (get claimed-amount schedule)))
    )
)

(define-public (claim-vested-tokens)
    (let
        (
            (schedule (unwrap! (map-get? vesting-schedules tx-sender) err-not-found))
            (claimable (unwrap! (calculate-claimable-amount tx-sender) err-not-found))
        )
        (asserts! (> claimable u0) err-not-vested)
        (asserts! (not (get revoked schedule)) err-invalid-params)
        
        (map-set vesting-schedules tx-sender 
            (merge schedule {claimed-amount: (+ (get claimed-amount schedule) claimable)})
        )
        
        (map-set token-balances tx-sender 
            (+ (default-to u0 (map-get? token-balances tx-sender)) claimable)
        )
        
        (ok claimable)
    )
)

(define-public (revoke-vesting (beneficiary principal))
    (let
        (
            (schedule (unwrap! (map-get? vesting-schedules beneficiary) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-standard beneficiary) err-invalid-principal)
        (asserts! (get revocable schedule) err-unauthorized)
        (asserts! (not (get revoked schedule)) err-already-claimed)
        
        (map-set vesting-schedules beneficiary 
            (merge schedule {revoked: true})
        )
        
        (ok true)
    )
)

;; Admin Functions

(define-public (mint (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-standard recipient) err-invalid-principal)
        (asserts! (> amount u0) err-invalid-amount)
        
        (map-set token-balances recipient 
            (+ (default-to u0 (map-get? token-balances recipient)) amount)
        )
        (ok true)
    )
)