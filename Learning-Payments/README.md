# EduConnect - Decentralized Educational Services Marketplace

## Overview

EduConnect is a blockchain-based platform built on the Stacks blockchain that enables direct connections between educators and learners. The smart contract facilitates secure peer-to-peer educational services with built-in escrow payment protection, session lifecycle management, bilateral rating systems, and administrative dispute resolution.

## Key Features

- **Secure Escrow Payments**: Funds are held in escrow until session completion
- **Session Lifecycle Management**: Structured workflow from booking to completion
- **Bilateral Rating System**: Both educators and learners can rate each other
- **Dispute Resolution**: Administrative system for handling conflicts
- **Platform Commission**: 2% commission on all transactions
- **Profile Management**: Separate registration systems for educators and learners

## Core Concepts

### User Roles

**Educators (Tutors)**
- Register with display name, expertise areas, and hourly rate
- Can accept or reject session requests
- Control availability status
- Receive payments after session completion
- Build reputation through ratings

**Learners (Students)**
- Register with display name
- Book sessions with educators
- Pay upfront with escrow protection
- Rate educators after session completion
- Track spending and session history

**Contract Administrator**
- Resolve disputes between parties
- Manage platform operations
- Withdraw accumulated platform revenue

### Session Lifecycle

Sessions progress through the following states:

1. **Awaiting Confirmation** (Status 0): Learner books and funds session
2. **Confirmed by Tutor** (Status 1): Educator accepts the booking
3. **Actively in Session** (Status 2): Session is currently taking place
4. **Successfully Completed** (Status 3): Session finished successfully
5. **Cancelled by Party** (Status 4): Session was cancelled
6. **Under Dispute Review** (Status 5): Dispute filed and under review

## Public Functions

### Registration Functions

#### `register-educator-profile`
Registers a new educator profile on the platform.

**Parameters:**
- `display-name` (string-ascii 50): Public display name (1-50 characters)
- `expertise-list` (list of strings): 1-10 subject areas (each 1-30 characters)
- `hourly-rate` (uint): Rate per hour in microSTX (must be greater than 0)

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-INVALID-INPUT`: Invalid name or expertise list format
- `ERR-INVALID-AMOUNT`: Hourly rate is zero or invalid
- `ERR-ALREADY-REGISTERED`: Principal already registered as educator

#### `register-learner-profile`
Registers a new learner profile on the platform.

**Parameters:**
- `display-name` (string-ascii 50): Public display name (1-50 characters)

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-INVALID-INPUT`: Invalid display name format
- `ERR-ALREADY-REGISTERED`: Principal already registered as learner

### Session Management Functions

#### `book-educational-session`
Creates a new session booking and transfers payment to escrow.

**Parameters:**
- `educator-address` (principal): Address of the educator to book
- `subject-matter` (string-ascii 30): Topic of the session (1-30 characters)
- `start-block` (uint): Block height when session should start (must be future)
- `hours` (uint): Duration in hours (must be greater than 0)

**Returns:** `(ok session-id)` with the new session identifier

**Errors:**
- `ERR-TUTOR-NOT-FOUND`: Educator not registered
- `ERR-STUDENT-NOT-FOUND`: Learner not registered
- `ERR-INVALID-INPUT`: Invalid subject matter format
- `ERR-INVALID-AMOUNT`: Invalid duration
- `ERR-INVALID-TIME-SLOT`: Start block is in the past
- `ERR-TUTOR-NOT-AVAILABLE`: Educator not accepting students
- `ERR-INSUFFICIENT-BALANCE`: Learner has insufficient STX

**Payment Calculation:**
```
Base Cost = Hourly Rate × Hours
Platform Commission = Base Cost × 2%
Total Payment = Base Cost + Platform Commission
```

#### `confirm-session-booking`
Educator accepts a pending session request.

**Parameters:**
- `session-id` (uint): Identifier of the session to confirm

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-SESSION-NOT-FOUND`: Session does not exist
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not the session educator
- `ERR-INVALID-STATUS`: Session is not in awaiting confirmation status

#### `start-active-session`
Marks a confirmed session as actively in progress.

**Parameters:**
- `session-id` (uint): Identifier of the session to start

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-SESSION-NOT-FOUND`: Session does not exist
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not the session educator
- `ERR-INVALID-STATUS`: Session is not in confirmed status

#### `complete-active-session`
Marks an active session as successfully completed.

**Parameters:**
- `session-id` (uint): Identifier of the session to complete

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-SESSION-NOT-FOUND`: Session does not exist
- `ERR-UNAUTHORIZED-ACCESS`: Caller is not the session educator
- `ERR-INVALID-STATUS`: Session is not in active status

#### `release-escrowed-payment`
Releases payment from escrow to the educator after session completion.

**Parameters:**
- `session-id` (uint): Identifier of the completed session

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-SESSION-NOT-FOUND`: Session does not exist
- `ERR-SESSION-NOT-COMPLETED`: Session is not marked as completed
- `ERR-PAYMENT-ALREADY-PROCESSED`: Payment already released
- `ERR-TUTOR-NOT-FOUND`: Educator profile not found
- `ERR-STUDENT-NOT-FOUND`: Learner profile not found

**Effects:**
- Transfers educator payment to educator's address
- Updates educator's lifetime revenue
- Updates learner's spending and session count
- Records platform commission

## Data Structures

### Educator Registry
```clarity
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
```

### Learner Registry
```clarity
{
    public-display-name: (string-ascii 50),
    total-sessions-completed: uint,
    lifetime-amount-spent: uint,
    profile-created-at-block: uint
}
```

### Educational Session Ledger
```clarity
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
```

## Error Codes

- `u100`: Unauthorized access
- `u101`: Tutor not found
- `u102`: Student not found
- `u103`: Session not found
- `u104`: Insufficient balance
- `u105`: Invalid amount
- `u106`: Session already exists
- `u107`: Invalid status
- `u108`: Payment already processed
- `u109`: Rating out of range
- `u110`: Cannot rate self
- `u111`: Session not completed
- `u112`: Dispute already exists
- `u113`: Invalid time slot
- `u114`: Tutor not available
- `u115`: Already registered
- `u116`: Invalid input

## Usage Example

### For Educators

1. Register as an educator:
```clarity
(contract-call? .educonnect register-educator-profile 
    "Dr. Smith" 
    (list "Mathematics" "Physics") 
    u50000000)
```

2. Confirm a booking:
```clarity
(contract-call? .educonnect confirm-session-booking u1)
```

3. Start the session:
```clarity
(contract-call? .educonnect start-active-session u1)
```

4. Complete the session:
```clarity
(contract-call? .educonnect complete-active-session u1)
```

5. Release payment:
```clarity
(contract-call? .educonnect release-escrowed-payment u1)
```

### For Learners

1. Register as a learner:
```clarity
(contract-call? .educonnect register-learner-profile "John Doe")
```

2. Book a session:
```clarity
(contract-call? .educonnect book-educational-session 
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
    "Calculus Tutorial" 
    u1000 
    u2)
```

## Security Considerations

- Funds are held in escrow until session completion
- Only authorized parties can modify session states
- Input validation prevents malformed data
- Rating system prevents self-rating
- Platform commission is automatically deducted
- Dispute resolution system for conflict management

## Platform Economics

- Commission Rate: 2% (200 basis points)
- Commission is collected on base session cost
- Educators receive 100% of their quoted rate
- Platform revenue accumulates in contract