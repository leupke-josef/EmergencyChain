# EmergencyChain

Crisis coordination voting contract for time-critical decision-making featuring accelerated voting windows and oracle-verified emergency authorization.

## Overview

EmergencyChain is a Clarity smart contract built for the Stacks blockchain that enables decentralized crisis management through time-sensitive voting mechanisms. The contract implements a severity-based voting system with accelerated windows for critical emergencies, oracle verification for authenticity, and emergency override capabilities for extreme situations.

## Features

- **Severity-Based Voting Windows**: Four levels of emergency severity with progressively shorter voting periods
  - Low: 144 blocks (~24 hours)
  - Medium: 72 blocks (~12 hours)
  - High: 36 blocks (~6 hours)
  - Critical: 12 blocks (~2 hours)

- **Oracle Verification System**: Authorized oracles can verify the legitimacy of emergencies, adding an additional layer of trust and security

- **Emergency Override Mechanism**: Critical emergencies verified by oracles can be resolved immediately without waiting for the full voting period

- **Configurable Quorum**: Contract owner can adjust the required quorum percentage (default 51%) for emergency approval

- **Role-Based Access Control**: Separate authorization for voters and oracles with owner-controlled management

- **Vote Tracking**: Comprehensive vote recording with timestamps and prevention of double voting

- **Emergency Resolution**: Automated resolution based on vote counts and quorum requirements

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 3.0
- **Contract Version**: 1.0.0
- **Default Quorum**: 51%
- **Severity Levels**: 4 (Low, Medium, High, Critical)

### Emergency Data Structure

Each emergency contains:
- Creator principal
- Title (max 256 ASCII characters)
- Description (max 1024 UTF-8 characters)
- Severity level (1-4)
- Creation block height
- Voting deadline
- Vote counts (yes/no)
- Active and resolved status
- Oracle verification status
- Final resolution

### Vote Data Structure

Each vote contains:
- Boolean vote value (yes/no)
- Block height when vote was cast

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) 2.0 or higher
- [Node.js](https://nodejs.org/) 16.x or higher (optional, for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd EmergencyChain
```

2. Navigate to the contract directory:
```bash
cd EmergencyChain_contract
```

3. Install dependencies (if using Node.js):
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating an Emergency

```clarity
(contract-call? .EmergencyChain create-emergency
  "System Outage"
  u"Critical infrastructure failure requiring immediate attention"
  u4  ;; Critical severity
)
```

### Oracle Verification

```clarity
(contract-call? .EmergencyChain oracle-verify-emergency u1)
```

### Casting a Vote

```clarity
(contract-call? .EmergencyChain cast-vote
  u1     ;; emergency-id
  true   ;; vote yes
)
```

### Resolving an Emergency

```clarity
(contract-call? .EmergencyChain resolve-emergency u1)
```

### Emergency Override (Critical Only)

```clarity
(contract-call? .EmergencyChain emergency-override
  u1     ;; emergency-id
  true   ;; approve
)
```

### Querying Emergency Status

```clarity
(contract-call? .EmergencyChain get-emergency u1)
(contract-call? .EmergencyChain get-vote-status u1)
(contract-call? .EmergencyChain is-voting-open u1)
```

## Contract Functions Documentation

### Public Functions

#### Authorization Management

**add-oracle (oracle: principal)**
- Adds an authorized oracle
- Only callable by contract owner
- Returns: `(ok bool)`

**remove-oracle (oracle: principal)**
- Removes an authorized oracle
- Only callable by contract owner
- Returns: `(ok bool)`

**add-voter (voter: principal)**
- Adds an authorized voter
- Only callable by contract owner
- Returns: `(ok bool)`

**remove-voter (voter: principal)**
- Removes an authorized voter
- Only callable by contract owner
- Returns: `(ok bool)`

**set-quorum-percentage (new-quorum: uint)**
- Updates the quorum percentage (1-100)
- Only callable by contract owner
- Returns: `(ok bool)`

#### Emergency Operations

**create-emergency (title: string-ascii, description: string-utf8, severity: uint)**
- Creates a new emergency for voting
- Requires authorized voter
- Severity must be 1-4
- Returns: `(ok uint)` with emergency ID

**oracle-verify-emergency (emergency-id: uint)**
- Verifies an emergency's authenticity
- Requires authorized oracle
- Emergency must be active
- Returns: `(ok bool)`

**cast-vote (emergency-id: uint, vote-yes: bool)**
- Casts a vote on an active emergency
- Requires authorized voter
- Voting must be open (before deadline)
- One vote per voter per emergency
- Returns: `(ok bool)`

**resolve-emergency (emergency-id: uint)**
- Resolves an emergency after voting period
- Can be called by anyone
- Must be past voting deadline
- Emergency must be active and unresolved
- Returns: `(ok bool)`

**emergency-override (emergency-id: uint, approve: bool)**
- Immediately resolves a critical emergency
- Requires authorized oracle
- Emergency must be oracle-verified
- Only works for critical severity emergencies
- Returns: `(ok bool)`

### Read-Only Functions

**get-emergency (emergency-id: uint)**
- Returns complete emergency data
- Returns: `(ok (optional emergency))`

**get-vote (emergency-id: uint, voter: principal)**
- Returns vote information for a specific voter
- Returns: `(ok (optional vote))`

**is-authorized-oracle (oracle: principal)**
- Checks if a principal is an authorized oracle
- Returns: `bool`

**is-authorized-voter (voter: principal)**
- Checks if a principal is an authorized voter
- Contract owner is always authorized
- Returns: `bool`

**get-current-emergency-nonce**
- Returns the current emergency counter
- Returns: `(ok uint)`

**get-quorum-percentage**
- Returns the current quorum percentage
- Returns: `(ok uint)`

**is-voting-open (emergency-id: uint)**
- Checks if voting is currently open for an emergency
- Returns: `(ok bool)` or error

**get-vote-status (emergency-id: uint)**
- Returns vote statistics and status
- Returns: `(ok {yes-votes, no-votes, total-voters, voting-deadline, is-active, oracle-verified})`

## Deployment Guide

### Devnet Deployment

1. Configure Devnet settings in `settings/Devnet.toml`

2. Deploy using Clarinet console:
```bash
clarinet console
> ::deploy
```

3. Interact with the contract:
```clarity
(contract-call? .EmergencyChain get-quorum-percentage)
```

### Testnet Deployment

1. Update `settings/Testnet.toml` with your testnet configuration

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Note the contract address for frontend integration

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Ensure thorough testing on testnet

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify deployment on Stacks Explorer

## Security Notes

### Access Control

- **Contract Owner**: Has exclusive rights to manage oracles, voters, and quorum settings
- **Oracles**: Can verify emergencies and override critical situations
- **Voters**: Can create emergencies and cast votes
- The contract owner is automatically authorized as both oracle and voter upon deployment

### Important Considerations

1. **Oracle Trust**: The system relies on oracles for emergency verification. Ensure oracles are trustworthy and represent diverse interests.

2. **Emergency Override**: The override function bypasses normal voting for critical emergencies. This power should be used judiciously and only in genuine crises.

3. **Quorum Settings**: A quorum that's too high may prevent emergency resolution; too low may allow premature approvals. The default 51% is recommended.

4. **Voting Windows**: Critical severity emergencies have only ~2 hours for voting. Ensure sufficient authorized voters are available for rapid response.

5. **Immutability**: Once deployed, the contract logic cannot be changed. Thoroughly test all functionality before mainnet deployment.

6. **Vote Privacy**: All votes are public and permanently recorded on the blockchain.

7. **No Vote Delegation**: Voters must cast votes themselves; there is no delegation mechanism.

### Error Codes

- `u100`: Owner-only function called by non-owner
- `u101`: Not authorized (not a voter/oracle)
- `u102`: Emergency not found
- `u103`: Voting closed (deadline passed or trying to resolve before deadline)
- `u104`: Already voted
- `u105`: Invalid severity level
- `u106`: Emergency not active
- `u107`: Oracle not authorized
- `u108`: Emergency already resolved

## Development Workflow

1. Make changes to `contracts/EmergencyChain.clar`
2. Run syntax check: `clarinet check`
3. Write tests in the `tests/` directory
4. Run tests: `clarinet test`
5. Test in console: `clarinet console`
6. Deploy to devnet for integration testing
7. Deploy to testnet for public testing
8. Deploy to mainnet after thorough validation

## Contributing

When contributing to this project:

1. Ensure all tests pass
2. Follow Clarity best practices
3. Add tests for new functionality
4. Update documentation for any interface changes
5. Test on devnet and testnet before submitting

## License

This project is provided as-is for crisis coordination purposes. Review and customize according to your specific requirements before deployment.

## Support

For issues, questions, or contributions, please refer to the project repository.
