
A decentralized autonomous organization for motorcycle riders and bus operators to collectively govern fare pricing and operational decisions in local transportation networks.

## Overview

This smart contract enables transportation service providers (motorcycle riders, bus operators, etc.) to participate in a democratic governance system where they can:

- Register as transportation operators with specific vehicle types and routes
- Propose fare adjustments based on market conditions
- Vote on fare proposals using a weighted voting system
- Manage operator reputation and performance metrics
- Distribute revenue shares among active operators
- Handle dispute resolution through community voting

## Core Features

### Operator Management
- Registration system for motorcycle riders and bus operators
- Verification status tracking
- Performance scoring based on trips completed
- Route assignment and management

### Fare Governance
- Democratic proposal system for fare adjustments
- Voting mechanism with quorum requirements
- Time-locked execution of approved proposals
- Historical fare tracking and analytics

### Revenue Distribution
- Automated revenue pooling
- Fair distribution based on operator activity
- Withdrawal system for earned funds
- Transparent accounting

### Reputation System
- Trip completion tracking
- Passenger rating integration
- Performance-based rewards
- Penalties for service violations

## Contract Functions

### Public Functions
- `register-operator`: Join the DAO as a transportation provider
- `create-fare-proposal`: Propose new fare rates
- `vote-on-proposal`: Cast votes on active proposals
- `execute-proposal`: Implement approved fare changes
- `record-trip`: Log completed trips
- `claim-revenue`: Withdraw earned revenue
- `update-reputation`: Modify operator reputation scores

### Read-Only Functions
- `get-operator-details`: Retrieve operator information
- `get-current-fare`: Check active fare rates
- `get-proposal-status`: View proposal voting details
- `calculate-revenue-share`: Determine operator earnings
- `check-voting-power`: Query operator voting weight

## Technical Details

- **Language**: Clarity
- **Blockchain**: Stacks
- **Development Tool**: Clarinet
- **Minimum Operators**: 3 for DAO activation
- **Proposal Quorum**: 51% of active operators
- **Voting Period**: 1440 blocks (~10 days)

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Setup
```bash
clarinet check
clarinet test
```

### Deployment
Configure your deployment settings in `Clarinet.toml` and use:
```bash
clarinet deploy
```

## Governance Parameters

- Minimum stake for operator registration: 1000 STX
- Proposal creation threshold: 100 STX
- Vote duration: 1440 blocks
- Quorum requirement: 51%
- Execution delay: 144 blocks (~1 day)

## Security Considerations

- All fare changes require community approval
- Revenue distribution uses mathematical checks to prevent overflow
- Operator verification prevents sybil attacks
- Time-locks on critical operations
- Emergency pause mechanism for DAO administrators

## License

MIT License
