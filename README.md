# Token Vesting Contract for Stacks Blockchain

A production-ready smart contract for managing token vesting schedules on the Stacks blockchain, written in Clarity.

## Overview

This contract implements a flexible token vesting mechanism that allows an organization to distribute tokens to beneficiaries over time with customizable vesting schedules. It supports cliff periods, linear vesting, and optional revocation capabilities.

## Features

- **SIP-010 Compatible**: Implements the standard fungible token trait
- **Flexible Vesting Schedules**: Customizable start blocks, cliff periods, and vesting durations
- **Linear Vesting**: Tokens vest linearly between cliff and end blocks
- **Revocable Schedules**: Optional ability to revoke unvested tokens
- **Beneficiary Claims**: Users can claim vested tokens at any time
- **Owner Controls**: Contract owner can create schedules and mint tokens
- **Zero Errors/Warnings**: Clean, production-ready code

## Contract Architecture

### Key Components

1. **Token Management**
   - Standard SIP-010 fungible token implementation
   - Balance tracking and transfers
   - Minting restricted to contract owner

2. **Vesting Schedules**
   - Per-beneficiary vesting configurations
   - Tracks total allocation, claimed amounts, and time periods
   - Revocation state management

3. **Vesting Calculation**
   - Time-based vesting calculation (block-height based)
   - Cliff period support (no vesting until cliff)
   - Linear vesting after cliff period

## Usage

### Creating a Vesting Schedule

The contract owner can create vesting schedules for beneficiaries:

```clarity
(contract-call? .vesting-token create-vesting-schedule
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; beneficiary
    u1000000                                      ;; total-amount (1M tokens with 6 decimals)
    u100                                          ;; start-block
    u1000                                         ;; cliff-duration (1000 blocks)
    u10000                                        ;; vesting-duration (10000 blocks)
    true                                          ;; revocable
)
```

### Parameters Explained

- **beneficiary**: Principal address receiving the vested tokens
- **total-amount**: Total tokens to be vested (in smallest units)
- **start-block**: Block height when vesting begins
- **cliff-duration**: Blocks from start before any tokens vest
- **vesting-duration**: Total blocks for complete vesting
- **revocable**: Whether owner can revoke unvested tokens

### Claiming Vested Tokens

Beneficiaries can claim their vested tokens at any time:

```clarity
(contract-call? .vesting-token claim-vested-tokens)
```

### Checking Vesting Status

Query functions to check vesting information:

```clarity
;; Get full vesting schedule
(contract-call? .vesting-token get-vesting-schedule 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Calculate total vested amount
(contract-call? .vesting-token calculate-vested-amount 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Calculate claimable amount (vested - claimed)
(contract-call? .vesting-token calculate-claimable-amount 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Revoking a Vesting Schedule

For revocable schedules, the owner can revoke unvested tokens:

```clarity
(contract-call? .vesting-token revoke-vesting 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Vesting Calculation Logic

Tokens vest according to this formula:

1. **Before cliff**: 0 tokens vested
2. **After cliff, before end**: Linear vesting
   ```
   vested = (total_amount × (current_block - start_block)) / (end_block - start_block)
   ```
3. **After end block**: Full amount vested

### Example Timeline

For a schedule with:
- Total: 1,000,000 tokens
- Start: Block 1000
- Cliff: 1000 blocks (cliff at block 2000)
- Duration: 10,000 blocks (end at block 11,000)

| Block | Vested Tokens | Notes |
|-------|--------------|-------|
| 1000  | 0            | Vesting starts |
| 1999  | 0            | Still in cliff period |
| 2000  | 100,000      | Cliff ends, 10% vested |
| 6000  | 500,000      | 50% vested |
| 11,000| 1,000,000    | Fully vested |

## Security Features

- **Owner-Only Functions**: Schedule creation and revocation restricted to contract owner
- **Beneficiary Protection**: Only beneficiaries can claim their tokens
- **Double-Claim Prevention**: Tracks claimed amounts to prevent double claiming
- **Immutable Schedules**: Once created, schedules cannot be modified (only revoked if revocable)
- **Input Validation**: All parameters validated before schedule creation

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Caller is not the contract owner |
| u101 | err-not-found | Vesting schedule not found |
| u102 | err-already-exists | Vesting schedule already exists |
| u103 | err-not-vested | No tokens available to claim |
| u104 | err-invalid-params | Invalid parameters provided |
| u105 | err-already-claimed | Action already completed |
| u106 | err-unauthorized | Unauthorized action |

## Testing

Test the contract using the Clarinet testing framework:

```bash
# Run all tests
clarinet test

# Check contract syntax
clarinet check

# Deploy to testnet
clarinet deploy --testnet
```

## Deployment

1. **Testnet Deployment**
   ```bash
   clarinet deploy --testnet
   ```

2. **Mainnet Deployment**
   - Thoroughly test on testnet
   - Audit the contract
   - Deploy using Clarinet or Stacks CLI
   ```bash
   clarinet deploy --mainnet
   ```

## Common Use Cases

1. **Team Token Vesting**: Distribute tokens to team members with 1-year cliff and 4-year vesting
2. **Investor Vesting**: Token allocations for investors with custom schedules
3. **Advisor Grants**: Revocable vesting for advisors
4. **Community Rewards**: Non-revocable vesting for community contributors

## Integration Example

```typescript
import { ContractCallTransaction } from '@stacks/transactions';

// Create vesting schedule
const createSchedule = await makeContractCall({
  contractAddress: 'ST1...',
  contractName: 'vesting-token',
  functionName: 'create-vesting-schedule',
  functionArgs: [
    principalCV(beneficiary),
    uintCV(1000000),
    uintCV(startBlock),
    uintCV(cliffDuration),
    uintCV(vestingDuration),
    trueCV()
  ],
  senderKey: privateKey,
  network: new StacksTestnet()
});
```

## Best Practices

1. **Time Periods**: Use appropriate block durations (144 blocks ≈ 1 day on Stacks)
2. **Token Amounts**: Account for decimals when specifying amounts
3. **Testing**: Test vesting calculations thoroughly with various block heights
4. **Revocability**: Only make schedules revocable when necessary
5. **Monitoring**: Track vesting schedules and claim events