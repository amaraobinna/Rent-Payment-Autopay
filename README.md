# Rent Payment Autopay Smart Contract

A decentralized rent payment system built on Stacks blockchain using Clarity smart contracts. Enables automated rent collection with escrow deposits, tenant management, and transparent payment history.

## Overview

This smart contract facilitates automatic rent payments between landlords and tenants using an escrow-based system. Tenants deposit funds into the contract, and payments are processed automatically according to the property's payment schedule.

## Features

### For Landlords
- **Property Registration**: Create rental properties with custom rent amounts and payment schedules
- **Rent Updates**: Modify rent amounts as needed
- **Property Management**: Activate/deactivate properties
- **Automatic Payments**: Receive rent automatically from tenant escrow balances
- **Fee Structure**: 2% platform fee on all transactions (configurable by admin)

### For Tenants
- **Easy Onboarding**: Register for properties with initial deposit
- **Escrow System**: Maintain deposit balance for automatic payments
- **Payment Control**: Toggle autopay on/off at any time
- **Fund Management**: Add funds or withdraw remaining balance
- **Payment History**: View complete transaction history
- **Transparency**: Track all payments with unique IDs

### Platform Features
- **Secure Architecture**: Multi-level authorization and validation
- **Emergency Controls**: Contract pause mechanism for critical situations
- **Payment Tracking**: Comprehensive history of all transactions
- **Fee Management**: Configurable platform fees (max 10%)

## Contract Functions

### Property Management

#### `create-property`
```clarity
(create-property rent-amount payment-day property-address)
```
- **Parameters**: 
  - `rent-amount` (uint): Monthly rent in microSTX
  - `payment-day` (uint): Day of month for payment (1-31)
  - `property-address` (string): Property address
- **Returns**: Property ID
- **Caller**: Landlord

#### `update-rent-amount`
```clarity
(update-rent-amount property-id new-amount)
```
- **Parameters**: Property ID and new rent amount
- **Authorization**: Property landlord only

#### `deactivate-property`
```clarity
(deactivate-property property-id)
```
- **Authorization**: Property landlord only

### Tenant Functions

#### `register-tenant`
```clarity
(register-tenant property-id deposit-amount)
```
- **Parameters**: 
  - `property-id` (uint): Property to rent
  - `deposit-amount` (uint): Initial deposit (minimum = rent amount)
- **Action**: Transfers STX to contract escrow

#### `deposit-funds`
```clarity
(deposit-funds property-id amount)
```
- **Purpose**: Add funds to escrow balance
- **Returns**: New balance

#### `toggle-autopay`
```clarity
(toggle-autopay property-id)
```
- **Purpose**: Enable/disable automatic payments
- **Returns**: New autopay status

#### `withdraw-deposit`
```clarity
(withdraw-deposit property-id)
```
- **Purpose**: Withdraw remaining escrow balance
- **Returns**: Amount withdrawn

### Payment Processing

#### `process-rent-payment`
```clarity
(process-rent-payment property-id tenant)
```
- **Purpose**: Execute rent payment from tenant escrow
- **Requirements**:
  - Sufficient balance in escrow
  - Autopay enabled
  - Property active
  - Contract not paused
- **Distribution**:
  - Landlord receives: rent - platform fee
  - Platform receives: platform fee (2%)

### Read-Only Functions

#### `get-property`
```clarity
(get-property property-id)
```
Returns property details including landlord, rent amount, and status.

#### `get-tenant-info`
```clarity
(get-tenant-info property-id tenant)
```
Returns tenant data including balance, autopay status, and payment count.

#### `get-payment-history`
```clarity
(get-payment-history property-id tenant payment-id)
```
Returns specific payment record.

#### `is-payment-due`
```clarity
(is-payment-due property-id tenant)
```
Checks if payment is due based on payment day and last payment date.

#### `get-contract-status`
```clarity
(get-contract-status)
```
Returns contract state including pause status and total properties.

### Admin Functions

#### `set-platform-fee`
```clarity
(set-platform-fee new-fee)
```
- **Authorization**: Contract owner only
- **Constraint**: Max 10%

#### `toggle-contract-pause`
```clarity
(toggle-contract-pause)
```
- **Purpose**: Emergency pause/unpause contract
- **Authorization**: Contract owner only

#### `emergency-withdraw`
```clarity
(emergency-withdraw amount)
```
- **Purpose**: Emergency fund recovery
- **Authorization**: Contract owner only

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | err-owner-only | Action requires contract owner |
| u101 | err-not-found | Resource not found |
| u102 | err-unauthorized | Caller not authorized |
| u103 | err-insufficient-balance | Insufficient escrow balance |
| u104 | err-payment-failed | Payment processing failed |
| u105 | err-already-exists | Resource already exists |
| u106 | err-invalid-amount | Invalid amount provided |
| u107 | err-property-inactive | Property is not active |
| u108 | err-payment-not-due | Payment not yet due |
| u109 | err-already-paid | Payment already processed |

## Usage Example

### Landlord Flow
```clarity
;; 1. Create property with 1000 STX rent, due on 1st
(contract-call? .rent-autopay create-property u1000000000 u1 "123 Main St")

;; 2. Update rent if needed
(contract-call? .rent-autopay update-rent-amount u1 u1200000000)
```

### Tenant Flow
```clarity
;; 1. Register with 3-month deposit
(contract-call? .rent-autopay register-tenant u1 u3000000000)

;; 2. Add more funds when needed
(contract-call? .rent-autopay deposit-funds u1 u1000000000)

;; 3. Disable autopay if going on vacation
(contract-call? .rent-autopay toggle-autopay u1)
```

### Payment Processing
```clarity
;; Process payment (callable by anyone when due)
(contract-call? .rent-autopay process-rent-payment u1 'ST1TENANT123...)
```

## Security Considerations

1. **Escrow Protection**: All tenant funds held in contract until payment or withdrawal
2. **Authorization Checks**: Functions validate caller permissions
3. **Balance Verification**: Payments only process with sufficient funds
4. **Emergency Controls**: Admin can pause contract if needed
5. **No Reentrancy**: Uses Clarity's built-in protection against reentrancy attacks

## Deployment Notes

- **Network**: Stacks blockchain
- **Language**: Clarity v2
- **Dependencies**: None (uses standard Clarity functions)
- **Testing**: Deploy to testnet before mainnet

## Gas Optimization

- Efficient data structures using maps
- Minimal storage operations
- Optimized read-only functions
- Consolidated updates in single transactions

## Future Enhancements

- Multi-month payment scheduling
- Late fee calculations
- Dispute resolution mechanism
- Tenant credit scoring
- Property ratings and reviews
- Integration with property management platforms
