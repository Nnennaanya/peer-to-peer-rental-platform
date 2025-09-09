# Peer-to-Peer Rental Platform

## Overview

A decentralized platform for renting items like tools, vehicles, or equipment securely on blockchain. This system enables peer-to-peer rentals with smart contract-based agreements, secure deposits, and automated dispute resolution.

## Features

### Core Functionality
- **Secure Rental Agreements**: Smart contracts manage rental terms, deposits, and timelines automatically
- **Dispute Resolution**: Automated system to handle disputes between renters and owners
- **Deposit Management**: Secure handling of rental deposits with automatic release
- **Timeline Tracking**: Automated tracking of rental periods and deadlines

### Smart Contracts

#### 1. Rental Agreement Contract
- Creates binding rental agreements between parties
- Manages deposit collection and release
- Tracks rental periods and deadlines
- Handles automatic contract execution
- Supports various item types and rental terms

#### 2. Rental Dispute Resolution Contract
- Provides automated dispute handling mechanisms
- Manages evidence submission and review
- Implements fair resolution algorithms
- Handles penalty distribution
- Maintains dispute history and ratings

## Architecture

```
┌─────────────────┐    ┌──────────────────────┐
│   User Frontend │────│  Rental Agreement    │
└─────────────────┘    │  Smart Contract      │
                       └──────────────────────┘
                                │
                                │
                       ┌──────────────────────┐
                       │ Dispute Resolution   │
                       │ Smart Contract       │
                       └──────────────────────┘
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
1. Clone the repository
2. Navigate to project directory
3. Run `clarinet check` to verify contracts
4. Use `clarinet test` to run test suite

### Usage
1. Deploy contracts to chosen network
2. Initialize rental agreement with terms
3. Handle deposits and payments through contract
4. Use dispute resolution if conflicts arise

## Contract Specifications

### Rental Agreement Functions
- `create-rental`: Initialize new rental agreement
- `confirm-rental`: Confirm agreement by both parties
- `complete-rental`: Mark rental as completed
- `cancel-rental`: Cancel rental agreement
- `release-deposit`: Release deposit to appropriate party

### Dispute Resolution Functions
- `submit-dispute`: File a dispute claim
- `provide-evidence`: Submit supporting evidence
- `resolve-dispute`: Execute automated resolution
- `appeal-decision`: Request dispute review
- `finalize-resolution`: Complete dispute process

## Security Features
- Multi-signature requirements for high-value rentals
- Time-locked deposits with automatic release
- Reputation system integration
- Fraud detection mechanisms
- Emergency pause functionality

## Development Status
🚧 **In Development**

This project is currently under active development. Core features are being implemented and tested.

## Contributing
Please follow the established coding standards and ensure all tests pass before submitting pull requests.

## License
This project is licensed under the MIT License.

## Contact
For questions or support, please open an issue in the repository.
