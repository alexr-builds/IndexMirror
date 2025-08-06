# IndexMirror

A Stacks blockchain smart contract that enables synthetic exposure to major traditional stock market indices including S&P 500, NASDAQ, and Dow Jones Industrial Average through collateralized positions.

## 🎯 Overview

IndexMirror allows users to gain exposure to traditional financial indices using STX as collateral, creating synthetic positions that track the performance of major stock market indices without directly owning the underlying assets.

## ✨ Features

- **Multi-Index Support**: Track major indices (S&P 500, NASDAQ, Dow Jones)
- **Synthetic Token System**: Mint synthetic shares backed by STX collateral
- **Risk Management**: Built-in collateral ratio requirements and liquidation thresholds
- **Oracle Integration**: Price feed system with authorized oracle addresses
- **Real-time PnL**: Calculate profit/loss based on current vs entry prices
- **Position Health Monitoring**: Track collateralization ratios and liquidation risk
- **Emergency Controls**: Contract pause functionality for security

## 🔧 Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (v2.5)
- **Token Standard**: SIP-010 (Fungible Token)
- **Minimum Collateral Ratio**: 150%
- **Liquidation Threshold**: 130%
- **Price Precision**: Micro-units (1,000,000 units = $1)

## 📋 Supported Indices

| Index | Symbol | Starting Price |
|-------|--------|----------------|
| S&P 500 | SPX | $4,500 |
| NASDAQ Composite | NASDAQ | $15,000 |
| Dow Jones Industrial Average | DOW | $35,000 |

## 🚀 Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks smart contract development tool
- Node.js (v16 or higher)
- npm or yarn

### Setup

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd IndexMirror
   ```

2. **Install dependencies**
   ```bash
   cd IndexMirror_contract
   npm install
   ```

3. **Run tests**
   ```bash
   npm test
   ```

4. **Deploy to devnet**
   ```bash
   clarinet integrate
   ```

## 📖 Usage Examples

### Initialize Contract

```clarity
;; Initialize the contract with default index prices (owner only)
(contract-call? .IndexMirror initialize-indices)
```

### Open a Synthetic Position

```clarity
;; Open position with 1000 STX collateral on S&P 500
(contract-call? .IndexMirror open-position "SPX" u1000000000)
```

### Check Position Health

```clarity
;; Check if position is healthy (above liquidation threshold)
(contract-call? .IndexMirror get-position-health 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1)
```

### Close Position

```clarity
;; Close position and realize PnL
(contract-call? .IndexMirror close-position u1)
```

### Update Oracle Price

```clarity
;; Update S&P 500 price to $4,600 (oracle only)
(contract-call? .IndexMirror update-index-price "SPX" u4600000000)
```

## 📚 Contract Functions Documentation

### Public Functions

#### `initialize-indices`
- **Access**: Owner only
- **Purpose**: Initialize the contract with default index prices
- **Returns**: `(ok true)` on success

#### `set-oracle (oracle principal) (authorized bool)`
- **Access**: Owner only  
- **Purpose**: Add or remove authorized oracle addresses
- **Parameters**: Oracle address and authorization status

#### `update-index-price (index-name string-ascii) (new-price uint)`
- **Access**: Authorized oracles only
- **Purpose**: Update the current price of an index
- **Parameters**: Index symbol and new price in micro-units

#### `open-position (index-name string-ascii) (collateral-amount uint)`
- **Access**: Any user
- **Purpose**: Open a synthetic position with STX collateral
- **Returns**: Position ID and synthetic amount minted
- **Requirements**: Minimum 150% collateral ratio

#### `close-position (position-id uint)`
- **Access**: Position owner
- **Purpose**: Close position and realize profit/loss
- **Returns**: Return amount, PnL, and profit status

#### `toggle-contract-active`
- **Access**: Owner only
- **Purpose**: Emergency pause/unpause contract functionality

### Read-Only Functions

#### `get-index-info (index-name string-ascii)`
- **Returns**: Index price, last updated block, and active status

#### `get-position (user principal) (position-id uint)`  
- **Returns**: Complete position details including collateral and synthetic amounts

#### `get-position-health (user principal) (position-id uint)`
- **Returns**: Collateral ratio, health status, and liquidation risk

#### `get-contract-stats`
- **Returns**: Total positions, contract status, and collateral by index

#### `is-oracle (address principal)`
- **Returns**: Whether address is authorized as oracle

## 🏗️ Deployment Guide

### Local Development

1. **Start Clarinet console**
   ```bash
   clarinet console
   ```

2. **Deploy contract**
   ```clarity
   ::deploy_contract contracts/IndexMirror.clar
   ```

### Testnet Deployment

1. **Configure testnet settings**
   ```bash
   # Edit settings/Testnet.toml with your deployment address
   ```

2. **Deploy to testnet**
   ```bash
   clarinet deployments generate --devnet
   clarinet deployments apply -p deployments/default.testnet-plan.yaml
   ```

### Mainnet Deployment

1. **Update mainnet configuration**
   ```bash
   # Configure settings/Mainnet.toml
   ```

2. **Deploy to mainnet** 
   ```bash
   clarinet deployments generate --mainnet
   clarinet deployments apply -p deployments/default.mainnet-plan.yaml
   ```

## 🔒 Security Considerations

### Risk Management Features

- **Collateral Requirements**: Minimum 150% collateralization ratio
- **Liquidation Protection**: 130% threshold prevents undercollateralized positions  
- **Oracle Authorization**: Only authorized addresses can update prices
- **Emergency Controls**: Owner can pause contract in emergencies

### Important Security Notes

⚠️ **Price Oracle Risk**: Contract relies on external price feeds - ensure oracle reliability
⚠️ **Smart Contract Risk**: Code is unaudited - use at your own risk
⚠️ **Collateral Risk**: STX price volatility affects position safety
⚠️ **Liquidation Risk**: Positions below 130% ratio may face liquidation

### Best Practices

1. **Monitor Positions**: Regularly check collateral ratios via `get-position-health`
2. **Oracle Reliability**: Verify oracle uptime and accuracy before trusting price feeds
3. **Position Sizing**: Don't over-leverage positions relative to your STX holdings
4. **Emergency Planning**: Understand contract pause mechanisms and implications

## 🧪 Testing

Run the test suite to verify contract functionality:

```bash
# Run all tests
npm test

# Run tests with coverage report
npm run test:report

# Watch mode for development
npm run test:watch
```

## 📄 License

This project is licensed under the ISC License.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## 📞 Support

For questions, issues, or feature requests, please create an issue in the repository.

---

**Disclaimer**: This smart contract is experimental software. Use at your own risk. The contract has not been audited and may contain bugs or vulnerabilities. Always verify the contract code and understand the risks before interacting with it.