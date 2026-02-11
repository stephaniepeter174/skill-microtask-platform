
## Overview

This platform facilitates a decentralized marketplace where:
- Task creators post microtasks with specific requirements and token bounties
- Workers with verified skills claim and complete tasks
- Reviewers validate task completion
- Automatic token distribution upon successful verification
- Reputation scoring system for both workers and task creators

## Core Features

### Task Management
- Create tasks with custom requirements, deadlines, and reward amounts
- Set minimum skill levels required for task completion
- Cancel tasks before they are claimed (with refund)
- Track task status through lifecycle (open, claimed, submitted, completed, disputed)

### Worker Operations
- Claim available tasks matching skill level
- Submit completed work for review
- Build reputation through successful completions
- Earn platform tokens for verified work

### Review System
- Designated reviewers verify task completion
- Accept or reject submissions based on quality
- Dispute resolution mechanism
- Reviewer rewards for validation work

### Skill Verification
- Register and update skill levels
- Skill-based access control for tasks
- Progressive reputation building
- Performance tracking

### Token Economics
- Platform tokens (STX) for all transactions
- Configurable platform fees
- Automatic reward distribution
- Emergency withdrawal mechanisms

## Technical Architecture

### Smart Contract Components

**Data Structures:**
- Task registry with comprehensive metadata
- User profiles with skill levels and reputation scores
- Reviewer registry for validation
- Platform configuration parameters

**Access Control:**
- Contract owner privileges for administration
- Reviewer authorization system
- Task creator permissions
- Worker claim restrictions

**Safety Mechanisms:**
- Deadline enforcement
- Duplicate claim prevention
- Status validation checks
- Balance verification before operations

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js environment

### Installation

```bash
cd skill-microtask-platform
clarinet check
```

### Running Tests

```bash
npm test
```

### Contract Deployment

Deploy to testnet:
```bash
clarinet integrate
```

## Usage Examples

### Creating a Task
Task creators deposit tokens and define requirements including skill level, deadline, and reward amount.

### Claiming a Task
Workers with sufficient skill level can claim open tasks, locking them for completion.

### Submitting Work
After completing a task, workers submit their work hash for review.

### Verification
Authorized reviewers validate submissions and approve or reject based on quality criteria.

## Configuration

Platform parameters are configurable by the contract owner:
- Platform fee percentage
- Reviewer reward percentage
- Maximum task duration
- Minimum skill levels

## Security Considerations

- All token transfers are atomic
- Task deadlines prevent indefinite locks
- Multi-step verification prevents fraud
- Emergency functions for stuck scenarios
- Read-only functions for safe data access

## Platform Economics

The token flow ensures fair compensation:
1. Task creator deposits full reward + platform fee
2. Worker receives reward upon successful completion
3. Reviewer receives percentage of task reward
4. Platform collects fees for maintenance
5. Failed tasks refund to creator (minus processing)

## Future Enhancements

- Skill assessment challenges
- Multi-reviewer consensus
- Task templates and categories
- Worker teams for complex tasks
- Automated quality scoring
- Cross-chain token support

## License

MIT License

## Support

For questions or issues, please refer to the project documentation or submit an issue on the repository.
