# Technology Transfer Automation Smart Contract

## Overview

A comprehensive Clarity smart contract for managing technology transfers, licensing agreements, and automated royalty payments on the Stacks blockchain. This contract enables technology owners to register their intellectual property, initiate transfer requests, create licensing agreements, and manage royalty distributions in a transparent and automated manner.

## Core Features

### Technology Management
- Register new technologies with detailed metadata including title, description, category, patent information, and valuation
- Update technology status through a defined lifecycle
- Track ownership and transfer history
- Support for multiple technology categories and patent registrations

### Transfer Requests
- Initiate technology transfer requests with customizable terms
- Set transfer prices and royalty terms
- Define expiration blocks for time-limited offers
- Accept or cancel pending transfer requests
- Automated payment distribution including platform fees

### Licensing System
- Create flexible licensing agreements with customizable terms
- Support for different license types
- Time-bound licenses with start and end blocks
- Activation mechanism requiring licensee acceptance
- Termination options for both licensors and licensees

### Royalty Management
- Automated royalty calculation based on revenue percentages
- Payment tracking and historical records
- Cumulative royalty tracking per license
- Support for ongoing royalty payments throughout license duration

### Platform Administration
- Configurable platform fee structure
- Authorized evaluator management for technology assessment
- Contract owner controls for system parameters

## Constants

### Error Codes
- ERR-NOT-AUTHORIZED (u100): Unauthorized access attempt
- ERR-ALREADY-EXISTS (u101): Resource already exists
- ERR-NOT-FOUND (u102): Resource not found
- ERR-INVALID-STATUS (u103): Invalid status transition
- ERR-INSUFFICIENT-PAYMENT (u104): Payment amount insufficient
- ERR-TRANSFER-FAILED (u105): STX transfer failed
- ERR-EXPIRED (u106): Request or license expired
- ERR-INVALID-PARAMETERS (u107): Invalid function parameters
- ERR-NOT-ACTIVE (u108): Resource not in active status
- ERR-ALREADY-LICENSED (u109): Technology already licensed to party
- ERR-INVALID-INPUT (u110): Invalid input data

### Status Types
- STATUS-PENDING (u0): Awaiting approval or action
- STATUS-APPROVED (u1): Approved but not yet active
- STATUS-ACTIVE (u2): Currently active and operational
- STATUS-SUSPENDED (u3): Temporarily suspended
- STATUS-COMPLETED (u4): Successfully completed
- STATUS-REJECTED (u5): Rejected or cancelled

## Data Structures

### Technologies Map
Stores comprehensive information about registered technologies:
- owner: Technology owner principal
- title: Technology name (max 256 characters)
- description: Detailed description (max 1024 characters)
- category: Technology category (max 64 characters)
- patent-number: Optional patent identifier (max 128 characters)
- valuation: Technology valuation in microSTX
- royalty-percentage: Default royalty rate in basis points (0-10000)
- status: Current technology status
- created-at: Block height at registration
- metadata-uri: Optional URI for additional metadata (max 256 characters)

### Transfer Requests Map
Tracks technology transfer proposals:
- technology-id: Referenced technology identifier
- from-party: Current owner principal
- to-party: Prospective buyer principal
- transfer-price: Asking price in microSTX
- royalty-terms: Proposed royalty percentage
- expiry-block: Block height when offer expires
- status: Current request status
- initiated-at: Block height when created
- completed-at: Optional completion block height

### Licenses Map
Manages licensing agreements:
- technology-id: Licensed technology identifier
- licensor: License grantor principal
- licensee: License holder principal
- license-type: Type of license (max 32 characters)
- start-block: License activation block
- end-block: License expiration block
- license-fee: Upfront license fee in microSTX
- royalty-percentage: Ongoing royalty rate in basis points
- status: Current license status
- total-royalties-paid: Cumulative royalty payments

## Public Functions

### register-technology
Registers a new technology in the system.

Parameters:
- title: Technology name (string-ascii 256)
- description: Technology description (string-ascii 1024)
- category: Technology category (string-ascii 64)
- patent-number: Optional patent number (optional string-ascii 128)
- valuation: Technology valuation in microSTX (uint)
- royalty-percentage: Default royalty rate in basis points (uint, max 10000)
- metadata-uri: Optional metadata URI (optional string-ascii 256)

Returns: New technology ID (uint)

Validations:
- All string fields must be non-empty
- Valuation must be greater than zero
- Royalty percentage must not exceed 10000 basis points (100%)

### update-technology-status
Updates the status of an existing technology.

Parameters:
- technology-id: Target technology identifier (uint)
- new-status: New status value (uint)

Returns: Success boolean

Authorization: Contract owner or technology owner only

### initiate-transfer-request
Creates a technology transfer proposal.

Parameters:
- technology-id: Technology to transfer (uint)
- to-party: Prospective buyer principal
- transfer-price: Asking price in microSTX (uint)
- royalty-terms: Royalty percentage in basis points (uint)
- duration-blocks: Number of blocks until expiration (uint)

Returns: New transfer request ID (uint)

Requirements:
- Caller must be technology owner
- Technology must have STATUS-ACTIVE
- Transfer price must be greater than zero
- Royalty terms must not exceed 10000 basis points

### accept-transfer-request
Accepts a pending transfer request and executes the transfer.

Parameters:
- transfer-id: Transfer request identifier (uint)

Returns: Success boolean

Process:
1. Validates request status and expiration
2. Transfers payment from buyer to seller
3. Transfers platform fee to contract owner
4. Updates technology ownership
5. Updates ownership records and counters
6. Marks request as completed

Requirements:
- Caller must be the designated to-party
- Request must have STATUS-PENDING
- Request must not be expired
- Caller must have sufficient STX balance

### create-license
Creates a new licensing agreement for a technology.

Parameters:
- technology-id: Technology to license (uint)
- licensee: License recipient principal
- license-type: Type of license (string-ascii 32)
- duration-blocks: License duration in blocks (uint)
- license-fee: Upfront fee in microSTX (uint)
- royalty-percentage: Ongoing royalty rate in basis points (uint)

Returns: New license ID (uint)

Requirements:
- Caller must be technology owner
- Technology must have STATUS-ACTIVE
- Licensee must not already have an active license for this technology
- Royalty percentage must not exceed 10000 basis points

### activate-license
Activates a pending license by paying the required fee.

Parameters:
- license-id: License identifier (uint)

Returns: Success boolean

Process:
1. Validates license status
2. Processes license fee payment if applicable
3. Transfers platform fee to contract owner
4. Activates license
5. Updates licensee records

Requirements:
- Caller must be the designated licensee
- License must have STATUS-PENDING
- Caller must have sufficient STX balance for fees

### pay-royalty
Submits a royalty payment for an active license.

Parameters:
- license-id: License identifier (uint)
- revenue-amount: Revenue amount for royalty calculation (uint)

Returns: Calculated royalty amount (uint)

Process:
1. Calculates royalty based on revenue and license percentage
2. Transfers payment to licensor
3. Records payment details
4. Updates cumulative royalty total

Requirements:
- Caller must be the licensee
- License must have STATUS-ACTIVE
- License must not be expired
- Calculated royalty must be greater than zero

### terminate-license
Terminates an active license agreement.

Parameters:
- license-id: License identifier (uint)

Returns: Success boolean

Authorization: Either licensor or licensee can terminate

Requirements:
- License must have STATUS-ACTIVE

### update-technology-valuation
Updates the valuation of a registered technology.

Parameters:
- technology-id: Technology identifier (uint)
- new-valuation: Updated valuation in microSTX (uint)

Returns: Success boolean

Requirements:
- Caller must be technology owner
- New valuation must be greater than zero

### cancel-transfer-request
Cancels a pending transfer request.

Parameters:
- transfer-id: Transfer request identifier (uint)

Returns: Success boolean

Requirements:
- Caller must be the from-party (original requester)
- Request must have STATUS-PENDING

### add-authorized-evaluator
Grants evaluator privileges to a principal.

Parameters:
- evaluator: Principal to authorize

Returns: Success boolean

Authorization: Contract owner only

### remove-authorized-evaluator
Revokes evaluator privileges from a principal.

Parameters:
- evaluator: Principal to deauthorize

Returns: Success boolean

Authorization: Contract owner only

### update-platform-fee
Updates the platform fee percentage.

Parameters:
- new-fee-percentage: New fee in basis points (uint, max 1000)

Returns: Success boolean

Authorization: Contract owner only

Note: Maximum platform fee is capped at 1000 basis points (10%)

## Read-Only Functions

### get-technology
Retrieves complete information for a technology.

Parameters:
- technology-id: Technology identifier (uint)

Returns: Optional technology record

### get-transfer-request
Retrieves transfer request details.

Parameters:
- transfer-id: Transfer request identifier (uint)

Returns: Optional transfer request record

### get-license
Retrieves license agreement details.

Parameters:
- license-id: License identifier (uint)

Returns: Optional license record

### get-technology-count
Returns the total number of registered technologies.

Returns: Total count (uint)

### get-user-technology-count
Returns the number of technologies owned by a specific user.

Parameters:
- user: User principal

Returns: Technology count (uint)

### is-authorized-evaluator
Checks if a principal has evaluator privileges.

Parameters:
- user: Principal to check

Returns: Authorization status (bool)

### get-platform-fee-percentage
Returns the current platform fee percentage.

Returns: Fee percentage in basis points (uint)

### get-ownership-info
Retrieves ownership information for a technology.

Parameters:
- technology-id: Technology identifier (uint)
- owner: Owner principal

Returns: Optional ownership record with percentage and acquisition block

### get-licensee-info
Retrieves licensee information for a technology.

Parameters:
- licensee: Licensee principal
- technology-id: Technology identifier (uint)

Returns: Optional licensee record with license ID and active status

### calculate-transfer-cost
Calculates the total cost of a technology transfer including platform fees.

Parameters:
- technology-id: Technology identifier (uint)
- transfer-price: Proposed transfer price (uint)

Returns: Cost breakdown including transfer price, platform fee, and total cost

### get-current-block
Returns the current Stacks block height.

Returns: Current block height (uint)