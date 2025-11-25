# TreasureVault - Structured Asset Accumulation Protocol

A Clarity smart contract for the Stacks blockchain that enables disciplined wealth building through personal treasure vaults with milestone reward incentives.

## Overview

TreasureVault provides a structured savings mechanism where users can create personal vaults to accumulate STX tokens toward specific financial goals. The protocol incentivizes consistent saving behavior through an admin-managed milestone reward system while applying a small withdrawal fee to discourage early exits.

## Key Features

- **Personal Treasure Vaults**: Create customized savings vaults with target amounts and labels
- **Structured Contributions**: Define scheduled contribution amounts and intervals
- **Progress Tracking**: Real-time calculation of goal completion percentages
- **Milestone Rewards**: Admin can award bonus STX to encourage saving milestones
- **Transaction History**: Complete log of all deposits, withdrawals, and rewards
- **Flexible Management**: Update targets, pause/resume vaults, and manage auto-compounding
- **Early Withdrawal Penalty**: 1% fee (adjustable by admin) discourages premature withdrawals

## Core Functions

### User Functions

#### `create-treasure-vault`
Initialize a new savings vault with custom parameters.

**Parameters:**
- `vault-label`: Descriptive name (up to 50 characters)
- `target-amount`: Goal amount in microSTX
- `scheduled-contribution`: Planned periodic deposit amount
- `contribution-interval-blocks`: Blocks between scheduled deposits
- `auto-compound-rewards`: Whether to automatically reinvest milestone rewards

#### `deposit-to-vault`
Add funds to your active vault.

**Parameters:**
- `deposit-amount`: Amount of STX to deposit (in microSTX)

#### `withdraw-from-vault`
Withdraw funds from your vault (subject to withdrawal fee).

**Parameters:**
- `withdrawal-amount`: Amount to withdraw (in microSTX)

**Returns:** Net amount received after fee deduction

#### `update-target-amount`
Modify your vault's target goal.

**Parameters:**
- `new-target`: Updated target amount (in microSTX)

#### `toggle-vault-status`
Pause or reactivate your vault (prevents deposits when paused).

### Read-Only Functions

- `get-treasure-vault`: Retrieve complete vault details for an address
- `get-holder-metrics`: View lifetime contribution, withdrawal, and reward statistics
- `calculate-progress`: Get completion percentage and remaining balance
- `get-transaction-record`: Access specific transaction details
- `get-transaction-count`: View total transaction count for an address
- `get-withdrawal-fee`: Check current withdrawal fee rate
- `get-current-block-height`: Get current blockchain height

### Admin Functions

#### `award-milestone-reward`
Grant bonus STX to vault holders who reach saving milestones.

**Parameters:**
- `recipient`: Address receiving the reward
- `reward-amount`: Bonus amount (in microSTX)

**Access:** Contract admin only

#### `adjust-withdrawal-fee`
Modify the early withdrawal penalty rate.

**Parameters:**
- `new-fee`: Fee in basis points (max 1000 = 10%)

**Access:** Contract admin only

## Data Structures

### Treasure Vault
```clarity
{
  vault-label: string-ascii 50,
  target-amount: uint,
  current-holdings: uint,
  scheduled-contribution: uint,
  contribution-interval-blocks: uint,
  last-contribution-block: uint,
  vault-creation-block: uint,
  vault-active: bool,
  auto-compound-rewards: bool
}
```

### Holder Metrics
```clarity
{
  total-contributed: uint,
  total-withdrawn: uint,
  rewards-earned: uint
}
```

### Transaction Log
```clarity
{
  transaction-amount: uint,
  block-height: uint,
  transaction-type: string-ascii 20  // "deposit", "scheduled", "milestone"
}
```

## Error Codes

- `u100`: Admin-only operation
- `u101`: Vault not found for address
- `u102`: Vault already exists for address
- `u103`: Insufficient funds in vault
- `u104`: Invalid input parameter
- `u105`: Vault is frozen/inactive
- `u106`: Unauthorized operation

## Usage Example

```clarity
;; Create a vault to save 1000 STX
(contract-call? .treasure-vault create-treasure-vault 
  "Emergency Fund" 
  u1000000000  ;; 1000 STX in microSTX
  u100000000   ;; 100 STX scheduled contributions
  u1008        ;; ~1 week in blocks
  true)        ;; Auto-compound rewards

;; Make an initial deposit
(contract-call? .treasure-vault deposit-to-vault u50000000)  ;; 50 STX

;; Check progress
(contract-call? .treasure-vault calculate-progress tx-sender)
```

## Security Considerations

- Only one vault per address is allowed
- Withdrawal fees incentivize long-term commitment
- Admin privileges limited to reward distribution and fee adjustment
- All STX transfers are atomic and use Clarity's built-in safety features
- Vault pause functionality prevents deposits to inactive accounts
