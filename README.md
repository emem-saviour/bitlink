# BitLink: High-Performance Payment Channels for Bitcoin

[![Clarity Version](https://img.shields.io/badge/Clarity-2.0-blue.svg)](https://clarity-lang.org/)
[![Stacks](https://img.shields.io/badge/Stacks-2.0-orange.svg)](https://www.stacks.co/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Build Status](https://img.shields.io/badge/build-passing-brightgreen.svg)](https://github.com/emem-saviour/bitlink/actions)

## Overview

BitLink is a sophisticated smart contract that implements secure, bidirectional payment channels on the Stacks blockchain, enabling instant value transfer between parties while maintaining Bitcoin's security guarantees through Stacks' robust anchoring mechanism.

### Key Features

- **⚡ Instant Settlements**: Off-chain transaction finality with Bitcoin-grade security
- **🔒 Trustless Operations**: No intermediaries required for channel operations
- **⚖️ Dispute Resolution**: Configurable timelock periods with fair arbitration
- **💰 Dynamic Funding**: Multi-funding capabilities for channel management
- **🚨 Emergency Protocols**: Owner-controlled fund recovery for critical situations
- **🔗 Bitcoin Integration**: Native integration with Bitcoin's proof-of-work security

## Use Cases

- **Micropayments**: High-frequency, low-cost transactions
- **Streaming Payments**: Continuous value transfer for services
- **Gaming Transactions**: Real-time in-game payments
- **DeFi Applications**: Efficient liquidity management
- **IoT Payments**: Machine-to-machine value transfer

## Architecture

### Core Components

1. **Channel Registry**: Manages payment channel state and metadata
2. **Validation Engine**: Comprehensive input and state validation
3. **Cryptographic Layer**: Signature verification and message construction
4. **Dispute System**: Timelock-based conflict resolution
5. **Emergency Controls**: Owner-privileged recovery mechanisms

### Data Structures

```clarity
;; Primary channel registry
(define-map payment-channels
  {
    channel-id: (buff 32),
    party-a: principal,
    party-b: principal,
  }
  {
    total-funds: uint,
    balance-a: uint,
    balance-b: uint,
    status: bool,
    dispute-expiry: uint,
    sequence-number: uint,
  }
)
```

## Smart Contract API

### Channel Management

#### `establish-channel`

Creates a new bidirectional payment channel between two parties.

```clarity
(define-public (establish-channel
  (channel-id (buff 32))
  (counterparty principal)
  (funding-amount uint)
))
```

**Parameters:**

- `channel-id`: Unique 32-byte identifier for the channel
- `counterparty`: Principal address of the other party
- `funding-amount`: Initial STX funding amount

**Returns:** `(ok channel-id)` on success

#### `add-liquidity`

Adds additional funds to an existing active channel.

```clarity
(define-public (add-liquidity
  (channel-id (buff 32))
  (counterparty principal)
  (additional-amount uint)
))
```

#### `settle-channel`

Cooperatively closes a channel with dual-party consent.

```clarity
(define-public (settle-channel
  (channel-id (buff 32))
  (counterparty principal)
  (final-balance-a uint)
  (final-balance-b uint)
  (party-a-signature (buff 65))
  (party-b-signature (buff 65))
))
```

### Dispute Resolution

#### `challenge-channel-state`

Initiates a dispute with a claimed channel state.

```clarity
(define-public (challenge-channel-state
  (channel-id (buff 32))
  (counterparty principal)
  (claimed-balance-a uint)
  (claimed-balance-b uint)
  (state-signature (buff 65))
))
```

#### `finalize-dispute`

Executes final settlement after dispute period expires.

```clarity
(define-public (finalize-dispute
  (channel-id (buff 32))
  (counterparty principal)
))
```

### Query Functions

#### `get-channel-details`

Returns comprehensive channel information.

```clarity
(define-read-only (get-channel-details
  (channel-id (buff 32))
  (party-a principal)
  (party-b principal)
))
```

#### `get-dispute-time-remaining`

Calculates remaining blocks in dispute period.

```clarity
(define-read-only (get-dispute-time-remaining
  (channel-id (buff 32))
  (party-a principal)
  (party-b principal)
))
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `ERR_UNAUTHORIZED` | Caller lacks required permissions |
| 101 | `ERR_CHANNEL_ALREADY_EXISTS` | Channel with ID already exists |
| 102 | `ERR_CHANNEL_NOT_FOUND` | Specified channel does not exist |
| 103 | `ERR_INSUFFICIENT_BALANCE` | Insufficient funds for operation |
| 104 | `ERR_INVALID_SIGNATURE` | Cryptographic signature verification failed |
| 105 | `ERR_CHANNEL_CLOSED` | Operation attempted on closed channel |
| 106 | `ERR_DISPUTE_PERIOD_ACTIVE` | Dispute resolution period still active |
| 107 | `ERR_INVALID_PARAMETERS` | Invalid input parameters provided |

## Security Considerations

### Validation Framework

BitLink implements comprehensive validation at multiple levels:

- **Input Validation**: All parameters undergo strict format and range checks
- **State Validation**: Channel states are verified before operations
- **Cryptographic Validation**: Signatures are verified using Clarity's cryptographic primitives
- **Balance Validation**: Ensures conservation of funds across all operations

### Dispute Mechanism

The dispute resolution system provides security through:

- **Timelock Protection**: 1008 block (~1 week) dispute period
- **Unilateral Closure**: Either party can initiate dispute resolution
- **State Challenges**: Invalid states can be challenged with proof
- **Fair Settlement**: Final balances reflect the last valid signed state

### Emergency Protocols

- **Owner Controls**: Contract owner can recover funds in critical situations
- **Fail-Safe Design**: Multiple fallback mechanisms for fund protection
- **Audit Trail**: All operations emit verifiable on-chain events

## Development Setup

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0+
- Node.js v16+ (for testing framework)
- TypeScript v4.5+

### Installation

```bash
# Clone the repository
git clone https://github.com/emem-saviour/bitlink.git
cd bitlink

# Install dependencies
npm install

# Run contract checks
clarinet check

# Run tests
npm test
```

### Testing

The project includes comprehensive test suites:

```bash
# Run all tests
npm test

# Run specific test file
npm test -- bitlink.test.ts

# Generate test coverage
npm run test:coverage
```

### Contract Verification

```bash
# Syntax and type checking
clarinet check

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Deployment

### Testnet Deployment

```bash
clarinet deploy --testnet
```

### Mainnet Deployment

```bash
clarinet deploy --mainnet
```

## Usage Examples

### Basic Channel Operations

```typescript
// Establish a new payment channel
const channelId = "0x" + "01".repeat(32);
const counterparty = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
const fundingAmount = 1000000; // 1 STX in micro-STX

await contractCall({
  contractAddress: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM",
  contractName: "bitlink",
  functionName: "establish-channel",
  functionArgs: [
    bufferCV(channelId),
    principalCV(counterparty),
    uintCV(fundingAmount)
  ]
});
```

### Cooperative Settlement

```typescript
// Settle channel with agreed balances
const finalBalanceA = 600000;
const finalBalanceB = 400000;
const signatureA = "0x" + "00".repeat(65);
const signatureB = "0x" + "00".repeat(65);

await contractCall({
  contractAddress: contractAddress,
  contractName: "bitlink",
  functionName: "settle-channel",
  functionArgs: [
    bufferCV(channelId),
    principalCV(counterparty),
    uintCV(finalBalanceA),
    uintCV(finalBalanceB),
    bufferCV(signatureA),
    bufferCV(signatureB)
  ]
});
```

## Performance Characteristics

- **Gas Efficiency**: Optimized for minimal transaction costs
- **Throughput**: Supports high-frequency off-chain operations
- **Scalability**: Linear scaling with channel count
- **Latency**: Sub-second off-chain transaction confirmation

## Roadmap

### Phase 1: Core Implementation ✅

- [x] Basic channel operations
- [x] Dispute resolution
- [x] Emergency protocols

### Phase 2: Advanced Features 🚧

- [ ] Multi-hop routing
- [ ] Atomic swaps
- [ ] Fee optimization

### Phase 3: Ecosystem Integration 📋

- [ ] Wallet integration
- [ ] DeFi protocol connectors
- [ ] Cross-chain bridges

## Contributing

We welcome contributions! Please see our [Contributing Guide](CONTRIBUTING.md) for details.

### Development Process

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Clarity language team for smart contract capabilities
- Bitcoin community for security model inspiration
