# Carbon Vesting

A Clarity smart contract for managing time-locked carbon credit vesting schedules on the Stacks blockchain. This contract enables project developers to receive carbon credits over time with configurable cliff periods and linear vesting mechanisms.

## Overview

Carbon Vesting provides a decentralized solution for managing the distribution of carbon credits to project developers through programmable vesting schedules. The contract supports cliff periods, linear vesting over custom durations, and optional revocation capabilities, making it suitable for various carbon credit allocation scenarios.

## Features

- **Time-Locked Vesting**: Create vesting schedules with customizable start blocks, cliff periods, and duration
- **Linear Vesting Mechanism**: Credits vest linearly over the specified duration period
- **Cliff Period Support**: Define cliff periods where no credits vest until the cliff time has passed
- **Flexible Release**: Beneficiaries can release vested credits at any time once available
- **Revocation Control**: Optional revocable schedules allow creators to revoke unvested credits
- **Beneficiary Transfer**: Beneficiaries can transfer their vesting rights to another principal
- **Multi-Schedule Management**: Track multiple vesting schedules per beneficiary and creator
- **Transparent Tracking**: Query vested amounts, releasable amounts, and schedule details at any time

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Epoch**: Latest
- **Contract Name**: carbon-vesting
- **Maximum Schedules per Entity**: 100 vesting schedules per beneficiary/creator

### Data Structures

**Vesting Schedule**:
- `beneficiary`: Principal receiving the vested credits
- `start-block`: Block height when vesting begins
- `cliff-blocks`: Number of blocks before any credits vest
- `duration-blocks`: Total vesting duration in blocks
- `total-amount`: Total carbon credits to be vested
- `released-amount`: Amount already released to beneficiary
- `revoked`: Boolean indicating if schedule was revoked
- `revocable`: Boolean indicating if schedule can be revoked
- `creator`: Principal who created the vesting schedule

### Error Codes

- `u100`: Owner only operation
- `u101`: Vesting schedule not found
- `u102`: Unauthorized operation
- `u103`: Invalid parameters
- `u104`: Vesting schedule already exists
- `u105`: No credits available for release
- `u106`: Vesting has not started
- `u107`: Schedule already revoked

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) - For deployment and interaction

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd carbon-vesting
```

2. Navigate to the contract directory:
```bash
cd carbon-vesting_contract
```

3. Install dependencies and verify installation:
```bash
clarinet --version
```

4. Run tests (if available):
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Creating a Vesting Schedule

Create a vesting schedule for a beneficiary with a 1000-block cliff and 10000-block total duration:

```clarity
(contract-call? .carbon-vesting create-vesting-schedule
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; beneficiary
  u1000                                          ;; start-block
  u1000                                          ;; cliff-blocks
  u10000                                         ;; duration-blocks
  u1000000                                       ;; total-amount (carbon credits)
  true                                           ;; revocable
)
```

**Returns**: `(ok u0)` - The vesting ID

### Releasing Vested Credits

Beneficiaries can release their vested credits:

```clarity
(contract-call? .carbon-vesting release-credits u0)
```

**Returns**: `(ok <amount>)` - The amount of credits released

### Checking Vested Amount

Query the total vested amount for a schedule:

```clarity
(contract-call? .carbon-vesting get-vested-amount u0)
```

**Returns**: `(ok <amount>)` - Total vested credits at current block

### Checking Releasable Amount

Query how many credits are available to release:

```clarity
(contract-call? .carbon-vesting get-releasable-amount u0)
```

**Returns**: `(ok <amount>)` - Credits that can be released (vested - already released)

### Transferring Beneficiary Rights

Transfer vesting rights to a new beneficiary:

```clarity
(contract-call? .carbon-vesting transfer-beneficiary
  u0                                             ;; vesting-id
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; new-beneficiary
)
```

**Returns**: `(ok true)` on success

### Revoking a Vesting Schedule

Creators can revoke revocable schedules:

```clarity
(contract-call? .carbon-vesting revoke-vesting u0)
```

**Returns**: `(ok true)` on success

### Querying Beneficiary Vestings

Get all vesting IDs for a beneficiary:

```clarity
(contract-call? .carbon-vesting get-beneficiary-vestings
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
)
```

**Returns**: `{ vesting-ids: (list ...) }`

### Querying Creator Vestings

Get all vesting IDs created by a principal:

```clarity
(contract-call? .carbon-vesting get-creator-vestings
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
)
```

**Returns**: `{ vesting-ids: (list ...) }`

## Contract Functions Documentation

### Public Functions

#### `create-vesting-schedule`

Creates a new vesting schedule for carbon credits.

**Parameters**:
- `beneficiary` (principal): Address that will receive vested credits
- `start-block` (uint): Block height when vesting starts
- `cliff-blocks` (uint): Number of blocks before vesting begins
- `duration-blocks` (uint): Total vesting period in blocks
- `total-amount` (uint): Total carbon credits to vest
- `revocable` (bool): Whether the schedule can be revoked

**Validations**:
- `total-amount` must be greater than 0
- `duration-blocks` must be greater than 0
- `cliff-blocks` must be less than or equal to `duration-blocks`
- `start-block` must be greater than or equal to current block height
- Maximum 100 vesting schedules per beneficiary/creator

**Returns**: `(ok <vesting-id>)` or error

#### `release-credits`

Releases vested credits to the beneficiary.

**Parameters**:
- `vesting-id` (uint): ID of the vesting schedule

**Authorization**: Only the beneficiary can call this function

**Returns**: `(ok <amount>)` - Amount of credits released

#### `revoke-vesting`

Revokes a vesting schedule, stopping future vesting.

**Parameters**:
- `vesting-id` (uint): ID of the vesting schedule to revoke

**Authorization**: Only the creator can revoke, and only if `revocable` is true

**Effects**:
- Marks schedule as revoked
- Sets released amount to currently vested amount
- No further credits will vest

**Returns**: `(ok true)` or error

#### `transfer-beneficiary`

Transfers vesting beneficiary rights to a new principal.

**Parameters**:
- `vesting-id` (uint): ID of the vesting schedule
- `new-beneficiary` (principal): Address of the new beneficiary

**Authorization**: Only the current beneficiary can transfer

**Restrictions**: Cannot transfer revoked schedules

**Returns**: `(ok true)` or error

### Read-Only Functions

#### `get-vesting-schedule`

Retrieves complete vesting schedule details.

**Parameters**:
- `vesting-id` (uint): ID of the vesting schedule

**Returns**: Vesting schedule record or `none`

#### `get-vested-amount`

Calculates total vested amount at current block height.

**Parameters**:
- `vesting-id` (uint): ID of the vesting schedule

**Vesting Calculation**:
- Before cliff: 0 credits vested
- After cliff, before duration end: Linear vesting based on blocks passed
- After duration: All credits fully vested
- Revoked schedules: Returns released amount

**Returns**: `(ok <amount>)` or error

#### `get-releasable-amount`

Calculates credits available for release (vested but not yet released).

**Parameters**:
- `vesting-id` (uint): ID of the vesting schedule

**Returns**: `(ok <amount>)` or error

#### `get-beneficiary-vestings`

Returns all vesting IDs for a beneficiary.

**Parameters**:
- `beneficiary` (principal): Address to query

**Returns**: `{ vesting-ids: (list <ids>) }`

#### `get-creator-vestings`

Returns all vesting IDs created by a principal.

**Parameters**:
- `creator` (principal): Address to query

**Returns**: `{ vesting-ids: (list <ids>) }`

#### `get-next-vesting-id`

Returns the next vesting ID that will be assigned.

**Returns**: `(ok <next-id>)`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `carbon-vesting_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet integrate
```

3. Or deploy manually using Stacks CLI:
```bash
stacks deploy contract carbon-vesting \
  --contract-file contracts/carbon-vesting.clar \
  --network testnet
```

### Mainnet Deployment

1. Review and configure mainnet settings in `carbon-vesting_contract/settings/Mainnet.toml`

2. Audit the contract thoroughly before deployment

3. Deploy to mainnet:
```bash
stacks deploy contract carbon-vesting \
  --contract-file contracts/carbon-vesting.clar \
  --network mainnet
```

4. Verify the contract deployment on a Stacks explorer

### Post-Deployment

1. Verify contract address and save it for reference
2. Test basic functionality with small amounts first
3. Document the deployed contract address for users
4. Set up monitoring for contract interactions

## Security Notes

### Security Features

- **Access Control**: Functions enforce strict authorization checks (beneficiary-only, creator-only)
- **Parameter Validation**: All inputs are validated before state changes
- **Immutable Schedules**: Core schedule parameters cannot be modified after creation
- **Protected Transfers**: Only beneficiaries can transfer their vesting rights
- **Revocation Protection**: Only revocable schedules can be revoked, and only by creators

### Important Considerations

1. **Block-Based Timing**: Vesting is based on Stacks block height, which may not correspond exactly to wall-clock time due to variable block production rates

2. **No Token Integration**: This contract tracks vesting schedules but does not hold or transfer actual tokens. Integration with a carbon credit token contract is required for complete functionality

3. **Irrevocable Schedules**: Once created as non-revocable, schedules cannot be revoked under any circumstances

4. **Linear Vesting Only**: The contract implements linear vesting only. Other vesting curves require contract modifications

5. **List Limitations**: Maximum 100 vesting schedules per beneficiary/creator due to Clarity list size constraints

6. **No Pause Mechanism**: The contract does not include a pause functionality

7. **Creator Responsibility**: Creators should ensure adequate carbon credits are available to fulfill vesting obligations

### Best Practices

- Always test vesting schedules on testnet before mainnet deployment
- Use revocable schedules only when necessary and document the revocation terms
- Validate all parameters carefully when creating vesting schedules
- Consider time zone and block production variance when setting start blocks
- Monitor vesting schedules regularly for expected behavior
- Implement proper frontend validation to prevent user errors
- Consider integrating with a carbon credit token contract for automatic transfers
- Document all vesting schedules and their purposes for stakeholders

### Audit Recommendations

Before production use, consider:
- Professional smart contract audit
- Extensive testing of edge cases
- Formal verification of core logic
- Integration testing with carbon credit token contracts
- Simulation of various vesting scenarios
- Review of block-height based calculations

## License

Please refer to the LICENSE file in the repository for licensing information.

## Contributing

Contributions are welcome. Please submit issues and pull requests through the repository's issue tracker.

## Support

For questions or support, please open an issue in the repository or contact the maintainers.
