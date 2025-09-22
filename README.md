# InheritancePool

InheritancePool is a smart contract platform for Bitcoin inheritance planning on the Stacks blockchain. It enables users to create inheritance pools, deposit STX tokens, manage beneficiaries, and provide cross-chain AMM liquidity functionality for secure inheritance management.

## Features

- **Inheritance Pool Creation**: Create named inheritance pools with multiple beneficiaries and customizable inheritance delays
- **Multi-Beneficiary Support**: Support up to 10 beneficiaries per pool with percentage-based share allocation
- **Time-Locked Inheritance**: Configurable inheritance delay periods with owner heartbeat functionality
- **STX Token Management**: Deposit, withdraw, and manage STX tokens within inheritance pools
- **Owner Activity Tracking**: Heartbeat system to prevent premature inheritance claims
- **AMM Liquidity Pools**: Cross-chain automated market maker functionality for Bitcoin/STX pairs
- **Emergency Controls**: Contract pause/resume functionality for security
- **Beneficiary Claims**: Automatic share calculation and distribution to beneficiaries

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v2
- **Epoch**: 2.5
- **Minimum Deposit**: 1 STX (1,000,000 microSTX)
- **Minimum Inheritance Delay**: 144 blocks (~1 day)
- **Maximum Beneficiaries**: 10 per pool
- **Maximum Pools per Owner**: 50

## Architecture

### Core Data Structures

- **inheritance-pools**: Main pool data with owner, beneficiaries, balances, and status
- **beneficiary-shares**: Percentage allocation for each beneficiary
- **pool-owners**: Mapping of principals to their owned pool IDs
- **owner-activity**: Activity tracking for inheritance delay validation
- **amm-reserves**: AMM pool reserves for cross-chain functionality

### Pool Status States

- `pool-active` (1): Pool is active and accepting deposits/withdrawals
- `pool-locked` (2): Pool is locked and cannot be modified
- `pool-inherited` (3): Pool has been fully inherited by beneficiaries

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) (for development tools)
- Stacks wallet for testing

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd InheritancePool
```

2. Install dependencies:
```bash
cd InheritancePool_contract
npm install
```

3. Initialize Clarinet project:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating an Inheritance Pool

```clarity
;; Create a pool with 2 beneficiaries
(contract-call? .InheritancePool create-inheritance-pool
  "Family Trust Pool"
  (list 'SP1ABC...BENEFICIARY1 'SP2DEF...BENEFICIARY2)
  (list u7500 u2500)  ;; 75% and 25% shares
  u1440)  ;; 10 days inheritance delay
```

### Depositing STX

```clarity
;; Deposit 10 STX to pool ID 1
(contract-call? .InheritancePool deposit-stx u1 u10000000)
```

### Owner Heartbeat

```clarity
;; Send heartbeat to reset inheritance timer
(contract-call? .InheritancePool owner-heartbeat u1)
```

### Claiming Inheritance

```clarity
;; Beneficiary claims their inheritance share
(contract-call? .InheritancePool claim-inheritance u1)
```

### Withdrawing Funds (Owner)

```clarity
;; Owner withdraws 5 STX from pool
(contract-call? .InheritancePool withdraw-stx u1 u5000000)
```

## Contract Functions Documentation

### Public Functions

#### `create-inheritance-pool`
Creates a new inheritance pool with specified parameters.

**Parameters:**
- `pool-name`: ASCII string (max 64 chars) - Name for the pool
- `beneficiaries`: List of principal addresses (max 10)
- `shares`: List of percentage shares (must sum to 10000 = 100%)
- `inheritance-delay`: Number of blocks before inheritance can be claimed

**Returns:** `(response uint uint)` - Pool ID on success

#### `deposit-stx`
Deposits STX tokens into an existing inheritance pool.

**Parameters:**
- `pool-id`: Pool identifier
- `amount`: Amount in microSTX (minimum 1,000,000)

**Returns:** `(response uint uint)` - Deposited amount on success

#### `withdraw-stx`
Allows pool owner to withdraw STX before inheritance period.

**Parameters:**
- `pool-id`: Pool identifier
- `amount`: Amount to withdraw in microSTX

**Returns:** `(response uint uint)` - Withdrawn amount on success

#### `owner-heartbeat`
Resets the inheritance timer by updating owner activity.

**Parameters:**
- `pool-id`: Pool identifier

**Returns:** `(response bool uint)` - Success status

#### `claim-inheritance`
Allows beneficiaries to claim their inheritance share after delay period.

**Parameters:**
- `pool-id`: Pool identifier

**Returns:** `(response uint uint)` - Claimed amount on success

### Read-Only Functions

#### `get-pool-info`
Retrieves complete information about a specific pool.

**Parameters:**
- `pool-id`: Pool identifier

**Returns:** Pool data structure or none

#### `get-beneficiary-share`
Gets the percentage share of a specific beneficiary.

**Parameters:**
- `pool-id`: Pool identifier
- `beneficiary`: Principal address

**Returns:** Share percentage data or none

#### `is-inheritance-claimable`
Checks if inheritance can be claimed for a pool.

**Parameters:**
- `pool-id`: Pool identifier

**Returns:** `bool` - True if claimable

#### `calculate-inheritance-amount`
Calculates the inheritance amount for a specific beneficiary.

**Parameters:**
- `pool-id`: Pool identifier
- `beneficiary`: Principal address

**Returns:** `(response uint uint)` - Inheritance amount

#### `get-contract-stats`
Retrieves overall contract statistics.

**Returns:** Object with total pools, liquidity, and pause status

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy_contracts
```

3. Test functions:
```clarity
(contract-call? .InheritancePool get-contract-stats)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet publish --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Deploy with production settings:
```bash
clarinet publish --mainnet
```

## Security Considerations

### Access Controls
- Pool owners have exclusive control over deposits, withdrawals, and heartbeats
- Beneficiaries can only claim after the inheritance delay period
- Contract owner can pause/resume contract in emergencies

### Inheritance Protection
- Heartbeat mechanism prevents premature inheritance claims
- Configurable delay periods provide flexibility for different use cases
- Pool status tracking prevents unauthorized modifications

### Fund Safety
- STX tokens are held securely in the contract
- Withdrawal and claim functions include comprehensive validation
- Share percentages are validated to ensure 100% total allocation

### Known Limitations
- Maximum 10 beneficiaries per pool
- Bitcoin balance tracking is implemented but cross-chain functionality requires additional integration
- Contract pause affects all pools globally

## Error Codes

- `u100`: Owner only operation
- `u101`: Pool not found
- `u102`: Insufficient balance
- `u103`: Unauthorized access
- `u104`: Pool locked
- `u105`: Invalid amount
- `u106`: Beneficiary not found
- `u107`: Inheritance not due
- `u108`: Pool already exists

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For questions, issues, or contributions, please open an issue in the GitHub repository or contact the development team.