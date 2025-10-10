# 💼 Decentralized Freelancer Escrow Platform

A secure, trustless escrow system for freelance projects built on the Stacks blockchain using Clarity smart contracts.

## 🌟 Features

- 🔒 **Secure Fund Locking**: Client funds are locked in smart contract until milestones are completed
- 📋 **Milestone-Based Payments**: Break projects into milestones for progressive payments
- ✅ **Approval System**: Clients approve completed milestones before fund release
- ⚖️ **Dispute Resolution**: Built-in dispute handling with admin resolution
- 💰 **Withdrawal System**: Freelancers can withdraw approved payments anytime
- 🛡️ **Trustless Security**: No intermediary needed, everything handled by smart contract

## 🚀 Quick Start

### Creating an Escrow

```clarity
(contract-call? .decentralized-freelancer-escrow-platform create-escrow 'ST1FREELANCER-ADDRESS u1000000)
```

### Adding Milestones

```clarity
(contract-call? .decentralized-freelancer-escrow-platform add-milestone u1 "Complete homepage design" u300000)
(contract-call? .decentralized-freelancer-escrow-platform add-milestone u1 "Implement user authentication" u400000)
(contract-call? .decentralized-freelancer-escrow-platform add-milestone u1 "Deploy to production" u300000)
```

### Freelancer Workflow

```clarity
;; Submit completed milestone
(contract-call? .decentralized-freelancer-escrow-platform submit-milestone u1 u1)

;; Withdraw approved funds
(contract-call? .decentralized-freelancer-escrow-platform withdraw-funds)
```

### Client Workflow

```clarity
;; Approve completed milestone
(contract-call? .decentralized-freelancer-escrow-platform approve-milestone u1 u1)

;; Complete entire escrow
(contract-call? .decentralized-freelancer-escrow-platform complete-escrow u1)
```

## 📖 Contract Functions

### Public Functions

| Function | Description | Who Can Call |
|----------|-------------|--------------|
| `create-escrow` | Create new escrow agreement | Anyone (becomes client) |
| `add-milestone` | Add milestone to escrow | Client only |
| `submit-milestone` | Mark milestone as completed | Freelancer only |
| `approve-milestone` | Approve and release milestone payment | Client only |
| `withdraw-funds` | Withdraw available balance | Anyone with balance |
| `complete-escrow` | Mark entire project as completed | Client only |
| `cancel-escrow` | Cancel escrow after 24 hours | Client only |
| `dispute-milestone` | Dispute a submitted milestone | Client or Freelancer |
| `resolve-dispute` | Resolve disputed milestone | Contract owner only |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-escrow` | Get escrow details by ID |
| `get-milestone` | Get milestone details |
| `get-user-balance` | Get user's withdrawable balance |
| `get-milestone-count` | Get total milestones for escrow |

## 🔧 Usage Example

1. **Client creates escrow**: Locks 1000 STX for a web development project
2. **Client adds milestones**: 3 milestones worth 300, 400, and 300 STX respectively
3. **Freelancer submits work**: Marks milestone 1 as submitted when homepage is done
4. **Client approves**: Reviews work and approves milestone 1
5. **Freelancer withdraws**: Gets 300 STX payment for completed milestone
6. **Process repeats**: Until all milestones are completed

## 🛡️ Security Features

- ✅ Funds are locked in contract, not held by third parties
- ✅ Only authorized parties can perform actions
- ✅ 24-hour cooling period before escrow cancellation
- ✅ Dispute resolution system for conflicts
- ✅ Balance tracking prevents double-spending

## 🏗️ Project Structure

```
contracts/
└── Decentralized-Freelancer-Escrow-Platform.clar
tests/
├── unit/
└── integration/
```

## 🧪 Testing

Run the test suite with Clarinet:

```bash
clarinet test
```

## 📄 License

MIT License - Build amazing things! 🚀
