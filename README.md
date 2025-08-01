# VaultCoin Protocol

![License](https://img.shields.io/badge/license-MIT-blue.svg)
![Stacks](https://img.shields.io/badge/blockchain-Stacks-orange.svg)
![Clarity](https://img.shields.io/badge/language-Clarity-purple.svg)

## Overview

VaultCoin is a next-generation collateralized stablecoin infrastructure built on the Stacks blockchain. The protocol enables users to transform their Bitcoin holdings into productive capital by creating over-collateralized synthetic USD positions while maintaining full exposure to Bitcoin price appreciation.

### Key Features

- **Bitcoin-Collateralized Lending**: Deposit Bitcoin as collateral to mint synthetic USD tokens
- **Dynamic Interest Accrual**: Automated compound interest calculation on outstanding debt
- **Autonomous Liquidation**: Algorithmic liquidation engine to maintain system solvency
- **Real-time Price Oracles**: Integration with price feeds for accurate collateral valuation
- **Enterprise-grade Risk Management**: Multi-layered safety mechanisms and position monitoring

## System Overview

The VaultCoin protocol operates as a decentralized lending platform where users can:

1. **Deposit Bitcoin** as collateral into the protocol
2. **Mint synthetic USD tokens** (vault-usd) up to the maximum allowed loan-to-value ratio
3. **Manage positions** by adding collateral, repaying debt, or withdrawing excess collateral
4. **Earn yield** on Bitcoin holdings while accessing immediate liquidity

### Risk Parameters

| Parameter | Value | Description |
|-----------|--------|-------------|
| Minimum Collateral Ratio | 150% | Required overcollateralization for new positions |
| Liquidation Threshold | 120% | Collateralization ratio below which positions can be liquidated |
| Liquidation Penalty | 10% | Fee paid by borrowers upon liquidation |
| Minimum Loan Amount | 100 USD | Smallest debt position allowed |
| Interest Rate | ~10% APR | Dynamic interest accrual on outstanding debt |
| Price Feed Expiry | 24 hours | Maximum age for valid price data |

## Contract Architecture

### Core Components

#### 1. State Management

- **Administrative Variables**: Protocol ownership, pause state
- **Financial Metrics**: Total debt, collateral, and stability fees
- **Oracle Integration**: BTC price feeds with timestamp validation
- **Position Registry**: User collateral and debt tracking

#### 2. Position Management Functions

**`create-position`**

- Creates new collateralized debt positions
- Validates collateralization requirements
- Mints synthetic USD tokens to users

**`add-collateral`**

- Strengthens existing positions with additional BTC
- Improves collateralization ratios
- Reduces liquidation risk

**`repay-debt`**

- Reduces or eliminates outstanding debt
- Burns synthetic USD tokens
- Can trigger position closure upon full repayment

**`withdraw-collateral`**

- Extracts excess collateral while maintaining safety ratios
- Enforces minimum collateralization requirements

#### 3. Liquidation Engine

**`liquidate-position`**

- Executes liquidation of undercollateralized positions
- Enforces liquidation threshold checks
- Distributes liquidation penalties to protocol treasury

#### 4. Financial Calculations

- **Interest Accrual**: Compound interest calculation per block
- **Collateral Valuation**: Real-time USD value computation
- **Risk Assessment**: Position safety evaluation
- **Liquidation Mathematics**: Penalty and bonus calculations

## Data Flow

```mermaid
graph TD
    A[User Deposits BTC] --> B[Create Position]
    B --> C[Validate Collateral Ratio]
    C --> D[Mint Synthetic USD]
    D --> E[Update Position Registry]
    
    F[Oracle Price Update] --> G[Position Revaluation]
    G --> H{Collateralization Check}
    H -->|Safe| I[Continue Normal Operations]
    H -->|Unsafe| J[Liquidation Eligible]
    
    K[Interest Accrual] --> L[Update Debt]
    L --> M[Global State Update]
    
    N[Repayment] --> O[Burn Synthetic USD]
    O --> P[Reduce Debt]
    P -->|Full Repayment| Q[Close Position]
    P -->|Partial Repayment| R[Update Position]
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 1000 | ERR-NOT-AUTHORIZED | Unauthorized access attempt |
| 1001 | ERR-INSUFFICIENT-COLLATERAL | Inadequate collateral for operation |
| 1002 | ERR-POSITION-NOT-FOUND | User position does not exist |
| 1003 | ERR-UNDERCOLLATERALIZED | Position below minimum collateral ratio |
| 1004 | ERR-MINIMUM-LOAN-REQUIRED | Loan amount below minimum threshold |
| 1005 | ERR-INSUFFICIENT-DEBT | Repayment amount exceeds outstanding debt |
| 1006 | ERR-PRICE-EXPIRED | Oracle price data is stale |
| 1007 | ERR-PROTOCOL-PAUSED | Protocol operations temporarily suspended |
| 1008 | ERR-INVALID-AMOUNT | Invalid numerical parameter |
| 1009 | ERR-NO-PRICE-DATA | No oracle price data available |

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks smart contract development tool
- [Node.js](https://nodejs.org/) - For running tests and development scripts
- [Stacks Wallet](https://www.hiro.so/wallet) - For interacting with the protocol

### Installation

1. Clone the repository:

```bash
git clone https://github.com/adeshola-code/vault-coin.git
cd vault-coin
```

2. Install dependencies:

```bash
npm install
```

3. Run contract checks:

```bash
clarinet check
```

4. Execute tests:

```bash
npm test
```

### Usage Examples

#### Creating a Position

```clarity
;; Deposit 1 BTC (100,000,000 satoshis) and mint 30,000 synthetic USD
(contract-call? .vault-coin create-position u100000000 u3000000000000)
```

#### Adding Collateral

```clarity
;; Add 0.5 BTC to existing position
(contract-call? .vault-coin add-collateral u50000000)
```

#### Repaying Debt

```clarity
;; Repay 10,000 synthetic USD
(contract-call? .vault-coin repay-debt u1000000000000)
```

#### Checking Position

```clarity
;; Get position details for a user
(contract-call? .vault-coin get-position 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Testing

The protocol includes comprehensive test coverage:

```bash
# Run all tests
npm test

# Run specific test file
npm test -- vault-coin.test.ts

# Run with coverage
npm run test:coverage
```

## Security Considerations

- **Oracle Dependency**: The protocol relies on external price feeds for BTC/USD pricing
- **Liquidation Risk**: Users must monitor collateralization ratios to avoid liquidation
- **Smart Contract Risk**: Inherent risks associated with smart contract execution
- **Market Risk**: Exposure to Bitcoin price volatility affects collateral value

## Governance

The protocol includes administrative functions for:

- **Ownership Transfer**: Updating protocol administrator
- **Emergency Pause**: Temporarily halting protocol operations
- **Oracle Management**: Updating price feed data
- **Parameter Adjustment**: Modifying risk parameters (future versions)

## Roadmap

- [ ] Multi-collateral support (STX, other assets)
- [ ] Governance token implementation
- [ ] Cross-chain bridge integration
- [ ] Advanced liquidation strategies
- [ ] Yield farming mechanisms
- [ ] Insurance fund implementation

## Contributing

We welcome contributions from the community. Please read our [Contributing Guidelines](CONTRIBUTING.md) before submitting pull requests.

### Development Workflow

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run the test suite
6. Submit a pull request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
