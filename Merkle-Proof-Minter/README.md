# NFT Drop Platform with Merkle-Tree Authentication

A comprehensive Clarity smart contract for managing limited-edition digital collectible drops on the Stacks blockchain. This contract provides whitelist management, merkle proof verification, revenue distribution, and authenticity tracking for each minted item.

## Overview

This smart contract enables creators to launch NFT drops with configurable parameters including supply limits, pricing, time windows, and whitelist requirements. The platform uses merkle tree proofs for efficient whitelist verification and implements a platform fee structure with automatic revenue distribution.

## Core Features

### Drop Management
- Create and configure NFT drops with customizable parameters
- Set maximum supply, pricing, and time-based availability windows
- Toggle drop active status for emergency controls
- Support for both public and whitelist-restricted drops
- Metadata URI management for off-chain asset storage

### Whitelist System
- Merkle tree-based whitelist verification for gas efficiency
- Per-user mint quantity limits
- Batch whitelist registration supporting up to 100 participants
- Flexible whitelist approval system

### Revenue Distribution
- Automatic payment splitting between creator and platform
- Configurable platform fee (in basis points)
- Direct STX transfers to designated addresses
- Treasury address management

### Authenticity Tracking
- Unique identifier for each minted collectible
- Ownership tracking and transfer capabilities
- Authenticity scoring based on mint history and ownership duration
- Metadata hash verification for each item
- Timestamp tracking for mint and ownership events

### Analytics and Statistics
- Per-drop revenue tracking
- Participant count monitoring
- Individual user mint history
- Last mint timestamp recording
- Comprehensive drop metrics

## Contract Architecture

### Data Maps

**collection-drops**
Stores core drop configuration and state:
- Drop creator and identification
- Collection metadata (name, description, image URI)
- Supply parameters (maximum, current minted)
- Pricing information
- Time-based availability window
- Merkle tree root for whitelist verification
- Active status flag
- Metadata base URI

**participant-mint-records**
Tracks individual user minting activity:
- Total minted count per user per drop
- Last mint timestamp

**drop-whitelist-registry**
Manages whitelist permissions:
- Approval status
- Maximum allowed mints per user

**drop-revenue-statistics**
Aggregates drop performance metrics:
- Total unique participants
- Cumulative revenue
- Most recent mint timestamp

**verified-collectible-items**
Records individual NFT authenticity data:
- Current owner principal
- Original mint timestamp
- Metadata hash
- Authenticity rating score

### State Variables

- `drop-id-counter`: Auto-incrementing identifier for new drops
- `platform-fee-basis-points`: Platform fee percentage (default: 250 = 2.5%)
- `platform-treasury-address`: Recipient address for platform fees

## Key Functions

### Public Functions

#### initialize-new-drop
Creates a new NFT drop with specified parameters.

Parameters:
- collection-name (string-ascii 50): Display name for the collection
- collection-description (string-ascii 500): Detailed description
- collection-image-uri (string-ascii 200): URI for collection image
- metadata-base-uri (string-ascii 200): Base URI for token metadata
- maximum-supply (uint): Total number of items available
- item-price (uint): Price per item in microSTX
- drop-start-time (uint): Unix timestamp for drop start
- drop-end-time (uint): Unix timestamp for drop end
- merkle-tree-root (buff 32): Root hash of whitelist merkle tree
- whitelist-required (bool): Whether whitelist verification is needed

Returns: New drop identifier (uint)

Validations:
- Maximum supply must be greater than 0
- Start time must be in the future
- End time must be after start time
- Collection name and image URI must be non-empty
- Description must be valid (1-500 characters)
- Price must be within valid range
- Merkle root must be non-zero
- Metadata URI must start with "http" or "ipfs"

#### register-whitelist-participants
Batch registers addresses to the whitelist for a specific drop.

Parameters:
- drop-identifier (uint): Target drop ID
- participant-list (list 100): List of participant records containing address and mint limit

Returns: List of registration results

Requirements:
- Caller must be drop creator
- Drop must have whitelist enabled

#### execute-mint-with-merkle-proof
Mints NFTs with merkle proof verification.

Parameters:
- drop-identifier (uint): Target drop ID
- mint-quantity (uint): Number of items to mint
- merkle-proof-path (list 10 buff 32): Merkle proof path for verification

Returns: Transaction details including drop ID, minted quantity, total payment, and first item ID

Validations:
- Drop must be currently active (within time window)
- Sufficient supply remaining
- Mint quantity must be greater than 0
- If whitelist required: user must be whitelisted and within mint limit
- Merkle proof must be valid
- Payment must be successful

Process:
1. Verifies drop is active and has sufficient supply
2. Checks whitelist eligibility if required
3. Validates merkle proof
4. Processes payment distribution (platform fee + creator payment)
5. Updates drop mint count
6. Records participant mint history
7. Creates verified collectible items
8. Updates revenue statistics

#### toggle-drop-active-status
Toggles the active status of a drop.

Parameters:
- drop-identifier (uint): Target drop ID

Returns: New active status (bool)

Requirements:
- Caller must be drop creator

#### modify-platform-fee-rate
Updates the platform fee percentage.

Parameters:
- updated-fee-basis-points (uint): New fee in basis points (max 1000 = 10%)

Returns: Updated fee rate

Requirements:
- Caller must be contract owner

#### modify-treasury-address
Updates the platform treasury address.

Parameters:
- updated-treasury-address (principal): New treasury address

Returns: Updated treasury address

Requirements:
- Caller must be contract owner
- Address must not be contract itself

#### emergency-deactivate-drop
Immediately deactivates a drop.

Parameters:
- drop-identifier (uint): Target drop ID

Returns: Success boolean

Requirements:
- Caller must be contract owner or drop creator

#### transfer-verified-collectible-ownership
Transfers ownership of a verified collectible item.

Parameters:
- drop-identifier (uint): Drop ID
- collectible-item-id (uint): Item ID within drop
- new-owner-address (principal): Recipient address

Returns: Success boolean

Requirements:
- Caller must be current owner

### Read-Only Functions

#### fetch-drop-details
Retrieves complete drop configuration and state.

#### fetch-participant-mint-history
Gets mint history for a specific user and drop.

#### fetch-whitelist-eligibility
Checks whitelist status and mint limit for a user.

#### fetch-drop-revenue-statistics
Retrieves revenue metrics for a drop.

#### fetch-verified-collectible
Gets authenticity data for a specific collectible item.

#### fetch-platform-fee-rate
Returns current platform fee in basis points.

#### fetch-treasury-address
Returns current platform treasury address.

#### fetch-next-drop-identifier
Returns the next available drop ID.

#### check-drop-currently-active
Verifies if a drop is currently within its active time window and enabled.

#### compute-item-authenticity-score
Calculates authenticity score based on mint history and ownership duration.
Formula: (total_mints * 10) + (ownership_days) + 100

#### validate-merkle-tree-proof
Verifies a merkle proof against a given root hash.

## Error Codes

- ERR-UNAUTHORIZED-ACCESS (100): Caller lacks required permissions
- ERR-DROP-NOT-FOUND (101): Specified drop does not exist
- ERR-DROP-NOT-ACTIVE (102): Drop is not currently active
- ERR-DROP-TIME-ENDED (103): Drop time window has ended
- ERR-INSUFFICIENT-REMAINING-SUPPLY (104): Not enough items remaining
- ERR-ALREADY-MINTED-MAX (105): User has reached mint limit
- ERR-INVALID-MERKLE-PROOF (106): Merkle proof verification failed
- ERR-INVALID-MERKLE-ROOT-VALUE (107): Merkle root is invalid
- ERR-INVALID-DROP-IDENTIFIER (108): Invalid drop ID or parameters
- ERR-INVALID-PRICE-VALUE (109): Price outside valid range
- ERR-PAYMENT-TRANSFER-FAILED (110): STX transfer failed
- ERR-INVALID-TIME-RANGE (111): Invalid start/end time configuration
- ERR-INVALID-SUPPLY-AMOUNT (112): Supply must be greater than 0
- ERR-INVALID-METADATA-URI (113): Invalid or empty URI format
- ERR-WHITELIST-CAPACITY-EXCEEDED (114): Whitelist registration limit reached
- ERR-USER-NOT-WHITELISTED (115): User not on whitelist
- ERR-INVALID-DESCRIPTION-FORMAT (116): Description validation failed
- ERR-INVALID-TREASURY-ADDRESS (117): Invalid treasury address