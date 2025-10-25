# Marketplace Listing Smart Contract

A comprehensive decentralized marketplace smart contract built with Clarity for the Stacks blockchain. This contract enables users to list items for sale, purchase items with STX, and build reputation through a rating system.

## Features

### Core Functionality
- **List Items**: Create listings with price, description, and category
- **Purchase Items**: Buy items with automatic STX transfer
- **Cancel Listings**: Sellers can cancel their active listings
- **Update Prices**: Modify listing prices while active

### Advanced Features
- **Status Tracking**: Track listings through their lifecycle (Active, Sold, Cancelled)
- **Category System**: Organize items by categories
- **Platform Fees**: Configurable platform fee (default: 2%)
- **Statistics Tracking**: Comprehensive seller and buyer metrics
- **Reputation System**: Star ratings (1-5) with written reviews
- **Timestamp Tracking**: Records creation time using block height

## Contract Structure

### Data Maps

#### listings
Stores all marketplace listings with the following structure:
```clarity
{
  seller: principal,
  price: uint,
  item: string-ascii (max 100 chars),
  status: uint,
  category: string-ascii (max 50 chars),
  created-at: uint,
  buyer: optional principal
}
```

#### seller-stats
Tracks seller performance metrics:
```clarity
{
  total-listings: uint,
  total-sales: uint,
  total-revenue: uint
}
```

#### buyer-stats
Tracks buyer activity:
```clarity
{
  total-purchases: uint,
  total-spent: uint
}
```

#### seller-ratings
Individual ratings from buyers:
```clarity
{
  rating: uint (1-5),
  comment: string-ascii (max 200 chars)
}
```

#### seller-rating-summary
Aggregate rating data per seller:
```clarity
{
  total-ratings: uint,
  sum-ratings: uint
}
```

## Public Functions

### list-item
Create a new marketplace listing.

```clarity
(list-item (price uint) (item (string-ascii 100)) (category (string-ascii 50)))
```

**Parameters:**
- `price`: Price in microSTX (must be > 0)
- `item`: Item description (max 100 characters)
- `category`: Category name (max 50 characters)

**Returns:** Listing ID

**Example:**
```clarity
(contract-call? .market_list list-item u1000000 "Vintage Guitar" "Music")
```

### purchase-item
Purchase an active listing.

```clarity
(purchase-item (id uint))
```

**Parameters:**
- `id`: The listing ID to purchase

**Effects:**
- Transfers STX from buyer to seller (minus platform fee)
- Updates listing status to SOLD
- Records buyer information
- Updates seller and buyer statistics

**Errors:**
- `ERR_ITEM_NOT_FOUND`: Listing doesn't exist
- `ERR_NOT_ACTIVE`: Listing is not active
- `ERR_CANNOT_BUY_OWN_ITEM`: Cannot buy your own listing

### cancel-listing
Cancel an active listing (seller only).

```clarity
(cancel-listing (id uint))
```

**Parameters:**
- `id`: The listing ID to cancel

**Errors:**
- `ERR_ITEM_NOT_FOUND`: Listing doesn't exist
- `ERR_NOT_SELLER`: Only the seller can cancel
- `ERR_NOT_ACTIVE`: Listing is not active

### update-price
Update the price of an active listing (seller only).

```clarity
(update-price (id uint) (new-price uint))
```

**Parameters:**
- `id`: The listing ID
- `new-price`: New price in microSTX (must be > 0)

**Errors:**
- `ERR_ITEM_NOT_FOUND`: Listing doesn't exist
- `ERR_NOT_SELLER`: Only the seller can update
- `ERR_NOT_ACTIVE`: Listing is not active
- `ERR_INVALID_PRICE`: Price must be greater than 0

### rate-seller
Leave a rating for a seller after purchase (buyer only).

```clarity
(rate-seller (listing-id uint) (rating uint) (comment (string-ascii 200)))
```

**Parameters:**
- `listing-id`: The listing that was purchased
- `rating`: Star rating (1-5)
- `comment`: Written review (max 200 characters)

**Requirements:**
- Caller must be the buyer of the listing
- Rating must be between 1 and 5

## Read-Only Functions

### get-listing
Retrieve listing details by ID.

```clarity
(get-listing (id uint))
```

**Returns:** Listing data or none

### get-seller-stats
Get seller statistics.

```clarity
(get-seller-stats (seller principal))
```

**Returns:** Seller statistics or none

### get-buyer-stats
Get buyer statistics.

```clarity
(get-buyer-stats (buyer principal))
```

**Returns:** Buyer statistics or none

### get-seller-rating
Get average seller rating.

```clarity
(get-seller-rating (seller principal))
```

**Returns:**
```clarity
{
  average-rating: uint,  // Rating * 100 (e.g., 450 = 4.5 stars)
  total-ratings: uint
}
```

### get-rating
Get a specific rating.

```clarity
(get-rating (seller principal) (rater principal) (listing-id uint))
```

### is-listing-active
Check if a listing is currently active.

```clarity
(is-listing-active (id uint))
```

**Returns:** true or false

### get-platform-fee
Get current platform fee percentage.

```clarity
(get-platform-fee)
```

**Returns:** Fee percentage (default: u2 = 2%)

### get-total-listings
Get total number of listings created.

```clarity
(get-total-listings)
```

### get-next-id
Get the next listing ID that will be assigned.

```clarity
(get-next-id)
```

## Status Constants

- `STATUS_ACTIVE` (u1): Listing is active and available for purchase
- `STATUS_SOLD` (u2): Listing has been sold
- `STATUS_CANCELLED` (u3): Listing was cancelled by seller

## Error Codes

- `ERR_INVALID_PRICE` (u100): Price must be greater than 0
- `ERR_ITEM_NOT_FOUND` (u101): Listing does not exist
- `ERR_NOT_SELLER` (u102): Action requires seller privileges
- `ERR_ALREADY_SOLD` (u103): Item has already been sold
- `ERR_NOT_ACTIVE` (u104): Listing is not active
- `ERR_INSUFFICIENT_PAYMENT` (u105): Payment amount is insufficient
- `ERR_INVALID_STATUS` (u106): Invalid status or rating value
- `ERR_CANNOT_BUY_OWN_ITEM` (u107): Sellers cannot buy their own items

## Usage Examples

### Creating a Listing
```clarity
;; List a laptop for 500 STX
(contract-call? .market_list list-item u500000000 "MacBook Pro 2021" "Electronics")
;; Returns: (ok u1)
```

### Purchasing an Item
```clarity
;; Purchase listing #1
(contract-call? .market_list purchase-item u1)
;; Transfers STX and marks as sold
```

### Rating a Seller
```clarity
;; Rate the seller 5 stars
(contract-call? .market_list rate-seller u1 u5 "Great seller, fast shipping!")
```

### Checking Seller Reputation
```clarity
;; Get seller's average rating
(contract-call? .market_list get-seller-rating 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
;; Returns: (ok (some { average-rating: u475, total-ratings: u4 }))
;; This means 4.75 stars from 4 ratings
```

## Development & Testing

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development tool

### Running Tests
```bash
clarinet test
```

### Deploying
```bash
clarinet deploy
```

## Security Considerations

1. **No Escrow**: This contract does not include escrow functionality. Buyers directly transfer STX to sellers.
2. **Platform Fees**: Currently, platform fees are calculated but not collected. Implement fee collection in production.
3. **Rating Validation**: Only verified buyers can rate sellers, preventing fake reviews.
4. **Seller Protection**: Sellers can only cancel active listings, not sold ones.

## Future Enhancements

Potential improvements for future versions:
- [ ] Escrow system for buyer protection
- [ ] Dispute resolution mechanism
- [ ] Image/media attachment support via external storage
- [ ] Search and filtering by category
- [ ] Featured/promoted listings
- [ ] Offer/bidding system
- [ ] Multi-token support (SIP-010 fungible tokens)
- [ ] Contract ownership and fee collection

## License

MIT License

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## Contact

For questions or support, please open an issue in the repository.
