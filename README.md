MovePay is a blockchain-based fare management system for local transportation networks. Built on Stacks using Clarity smart contracts, it provides secure, transparent, and efficient payment processing for buses, trains, and other public transport services.

## Features

### Core Functionality
- **User Account Management**: Register and manage transport user accounts
- **Fare Payment Processing**: Process payments for various transport services
- **Route Management**: Define and manage transport routes with different fare structures
- **Balance Management**: Top-up and track user account balances
- **Transaction History**: Immutable record of all transport payments
- **Multi-Route Support**: Support for different transport lines with varying costs

### Smart Contract Features
- **Secure Payments**: All transactions are processed on-chain for transparency
- **Automated Fare Calculation**: Smart fare calculation based on route and distance
- **Admin Controls**: Administrative functions for route and fare management
- **Balance Tracking**: Real-time balance updates and low balance notifications
- **Payment Validation**: Comprehensive validation for all payment transactions

## Architecture

The MovePay system consists of a single main contract that handles:

1. **User Management**: Registration, balance tracking, and account operations
2. **Route Management**: Transport route definitions and fare structures
3. **Payment Processing**: Secure payment validation and processing
4. **Administrative Functions**: System configuration and management

## Contract Overview

### Data Structures
- **Users**: Account balances, registration status, and payment history
- **Routes**: Transport routes with associated fare information
- **Payments**: Transaction records with timestamps and route details
- **System Settings**: Administrative configuration and fee structures

### Main Functions
- `register-user`: Register a new transport user
- `top-up-balance`: Add funds to user account
- `pay-fare`: Process transport fare payment
- `add-route`: Add new transport route (admin only)
- `update-fare`: Update route fare structure (admin only)
- `get-balance`: Check user account balance
- `get-payment-history`: Retrieve user payment history

## Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- Stacks wallet for testing

### Installation
```bash
# Clone the project
git clone <repository-url>
cd movepay

# Install dependencies
npm install

# Check contracts
clarinet check

# Run tests
npm test
```

### Usage

1. **Deploy the Contract**: Deploy MovePay contract to Stacks network
2. **Register Users**: Users register with the system
3. **Top-up Balances**: Users add funds to their accounts
4. **Pay Fares**: Users pay for transport services
5. **Track Usage**: Monitor payments and balances

## Testing

The project includes comprehensive tests for all contract functions:

```bash
# Run all tests
npm test

# Run specific test file
npm test -- movepay-test
```

## Configuration

Contract configuration is managed through `Clarinet.toml` and includes:
- Network settings (devnet, testnet, mainnet)
- Contract deployment parameters
- Test account configurations

## Contributing

1. Fork the repository
2. Create a feature branch
3. Implement changes with tests
4. Run `clarinet check` to validate
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions:
- Create an issue in the repository
- Review the Clarity documentation
- Join the Stacks community forums

---

Built with ❤️ using Clarity and Stacks blockchain technology.