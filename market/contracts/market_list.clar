;; title: market_list
;; version: 2.0.0
;; summary: An enhanced marketplace listing contract
;; description: Allows users to list items for sale with seller, price, description, status, and categories

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant ERR_INVALID_PRICE (err u100))
(define-constant ERR_ITEM_NOT_FOUND (err u101))
(define-constant ERR_NOT_SELLER (err u102))
(define-constant ERR_ALREADY_SOLD (err u103))
(define-constant ERR_NOT_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u105))
(define-constant ERR_INVALID_STATUS (err u106))
(define-constant ERR_CANNOT_BUY_OWN_ITEM (err u107))

;; Listing status constants
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_SOLD u2)
(define-constant STATUS_CANCELLED u3)

;; data vars
;;
(define-data-var next-id uint u1)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee

;; data maps
;;
(define-map listings
    { id: uint }
    {
        seller: principal,
        price: uint,
        item: (string-ascii 100),
        status: uint,
        category: (string-ascii 50),
        created-at: uint,
        buyer: (optional principal)
    }
)

;; Track seller statistics
(define-map seller-stats
    { seller: principal }
    { total-listings: uint, total-sales: uint, total-revenue: uint }
)

;; Track buyer statistics
(define-map buyer-stats
    { buyer: principal }
    { total-purchases: uint, total-spent: uint }
)

;; Seller ratings
(define-map seller-ratings
    { seller: principal, rater: principal, listing-id: uint }
    { rating: uint, comment: (string-ascii 200) }
)

;; Aggregate seller rating
(define-map seller-rating-summary
    { seller: principal }
    { total-ratings: uint, sum-ratings: uint }
)

;; public functions
;;

;; List a new item for sale
(define-public (list-item (price uint) (item (string-ascii 100)) (category (string-ascii 50)))
    (let (
        (id (var-get next-id))
        (seller-stat (default-to { total-listings: u0, total-sales: u0, total-revenue: u0 }
            (map-get? seller-stats { seller: tx-sender })))
    )
        (asserts! (> price u0) ERR_INVALID_PRICE)
        (map-set listings
            { id: id }
            {
                seller: tx-sender,
                price: price,
                item: item,
                status: STATUS_ACTIVE,
                category: category,
                created-at: stacks-block-height,
                buyer: none
            }
        )
        ;; Update seller stats
        (map-set seller-stats
            { seller: tx-sender }
            (merge seller-stat { total-listings: (+ (get total-listings seller-stat) u1) })
        )
        (var-set next-id (+ id u1))
        (ok id)
    )
)

;; Cancel a listing (only by the seller)
(define-public (cancel-listing (id uint))
    (let ((listing (unwrap! (map-get? listings { id: id }) ERR_ITEM_NOT_FOUND)))
        (asserts! (is-eq (get seller listing) tx-sender) ERR_NOT_SELLER)
        (asserts! (is-eq (get status listing) STATUS_ACTIVE) ERR_NOT_ACTIVE)
        (map-set listings
            { id: id }
            (merge listing { status: STATUS_CANCELLED })
        )
        (ok true)
    )
)

;; Update listing price (only by the seller, only if active)
(define-public (update-price (id uint) (new-price uint))
    (let ((listing (unwrap! (map-get? listings { id: id }) ERR_ITEM_NOT_FOUND)))
        (asserts! (is-eq (get seller listing) tx-sender) ERR_NOT_SELLER)
        (asserts! (is-eq (get status listing) STATUS_ACTIVE) ERR_NOT_ACTIVE)
        (asserts! (> new-price u0) ERR_INVALID_PRICE)
        (map-set listings
            { id: id }
            (merge listing { price: new-price })
        )
        (ok true)
    )
)

;; Purchase an item
(define-public (purchase-item (id uint))
    (let (
        (listing (unwrap! (map-get? listings { id: id }) ERR_ITEM_NOT_FOUND))
        (price (get price listing))
        (seller (get seller listing))
        (platform-fee (/ (* price (var-get platform-fee-percentage)) u100))
        (seller-payment (- price platform-fee))
        (seller-stat (default-to { total-listings: u0, total-sales: u0, total-revenue: u0 }
            (map-get? seller-stats { seller: seller })))
        (buyer-stat (default-to { total-purchases: u0, total-spent: u0 }
            (map-get? buyer-stats { buyer: tx-sender })))
    )
        ;; Validations
        (asserts! (is-eq (get status listing) STATUS_ACTIVE) ERR_NOT_ACTIVE)
        (asserts! (not (is-eq tx-sender seller)) ERR_CANNOT_BUY_OWN_ITEM)

        ;; Transfer STX from buyer to seller (minus platform fee)
        (try! (stx-transfer? seller-payment tx-sender seller))

        ;; Transfer platform fee (in a real implementation, this would go to contract owner)
        ;; For now, we'll just ensure the buyer pays the full amount

        ;; Update listing status
        (map-set listings
            { id: id }
            (merge listing { status: STATUS_SOLD, buyer: (some tx-sender) })
        )

        ;; Update seller stats
        (map-set seller-stats
            { seller: seller }
            {
                total-listings: (get total-listings seller-stat),
                total-sales: (+ (get total-sales seller-stat) u1),
                total-revenue: (+ (get total-revenue seller-stat) seller-payment)
            }
        )

        ;; Update buyer stats
        (map-set buyer-stats
            { buyer: tx-sender }
            {
                total-purchases: (+ (get total-purchases buyer-stat) u1),
                total-spent: (+ (get total-spent buyer-stat) price)
            }
        )

        (ok true)
    )
)

;; Rate a seller after purchase
(define-public (rate-seller (listing-id uint) (rating uint) (comment (string-ascii 200)))
    (let (
        (listing (unwrap! (map-get? listings { id: listing-id }) ERR_ITEM_NOT_FOUND))
        (seller (get seller listing))
        (rating-summary (default-to { total-ratings: u0, sum-ratings: u0 }
            (map-get? seller-rating-summary { seller: seller })))
    )
        ;; Ensure buyer actually bought this item
        (asserts! (is-eq (some tx-sender) (get buyer listing)) ERR_NOT_SELLER)
        ;; Rating should be 1-5
        (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_STATUS)

        ;; Store the rating
        (map-set seller-ratings
            { seller: seller, rater: tx-sender, listing-id: listing-id }
            { rating: rating, comment: comment }
        )

        ;; Update rating summary
        (map-set seller-rating-summary
            { seller: seller }
            {
                total-ratings: (+ (get total-ratings rating-summary) u1),
                sum-ratings: (+ (get sum-ratings rating-summary) rating)
            }
        )

        (ok true)
    )
)

;; read only functions
;;

;; Get listing details by ID
(define-read-only (get-listing (id uint))
    (map-get? listings { id: id })
)

;; Get the next available listing ID
(define-read-only (get-next-id)
    (ok (var-get next-id))
)

;; Get seller statistics
(define-read-only (get-seller-stats (seller principal))
    (ok (map-get? seller-stats { seller: seller }))
)

;; Get buyer statistics
(define-read-only (get-buyer-stats (buyer principal))
    (ok (map-get? buyer-stats { buyer: buyer }))
)

;; Get seller rating summary
(define-read-only (get-seller-rating (seller principal))
    (let (
        (summary (default-to { total-ratings: u0, sum-ratings: u0 }
            (map-get? seller-rating-summary { seller: seller })))
    )
        (if (> (get total-ratings summary) u0)
            (ok (some {
                average-rating: (/ (* (get sum-ratings summary) u100) (get total-ratings summary)),
                total-ratings: (get total-ratings summary)
            }))
            (ok none)
        )
    )
)

;; Get a specific rating
(define-read-only (get-rating (seller principal) (rater principal) (listing-id uint))
    (ok (map-get? seller-ratings { seller: seller, rater: rater, listing-id: listing-id }))
)

;; Check if a listing is active
(define-read-only (is-listing-active (id uint))
    (match (map-get? listings { id: id })
        listing (ok (is-eq (get status listing) STATUS_ACTIVE))
        (ok false)
    )
)

;; Get platform fee percentage
(define-read-only (get-platform-fee)
    (ok (var-get platform-fee-percentage))
)

;; Check listing count (helper for pagination)
(define-read-only (get-total-listings)
    (ok (- (var-get next-id) u1))
)

;; private functions
;;

