# DecentralWork

A blockchain-powered decentralized freelance platform that addresses trust issues, payment delays, and dispute resolutions in remote work, enabling secure, transparent collaborations between freelancers and clients — all on-chain using Clarity smart contracts on the Stacks blockchain.

---

## Overview

DecentralWork consists of four main smart contracts that together form a decentralized ecosystem for remote freelancers and clients:

1. **Job Marketplace Contract** – Handles job postings, bidding, and matching freelancers with clients.
2. **Escrow Payment Contract** – Manages secure fund escrows, milestone-based releases, and automated payments.
3. **Dispute Resolution DAO Contract** – Enables community-governed dispute handling with token-weighted voting.
4. **Reputation and Rewards Contract** – Tracks user reputations and distributes incentive tokens for successful collaborations.

This platform solves real-world problems in remote work, such as unreliable payments, lack of trust in cross-border dealings, and inefficient dispute processes, by leveraging blockchain for transparency, automation, and community governance.

---

## Features

- **Decentralized job marketplace** for posting gigs and bidding with smart contract enforcement  
- **Escrow-based payments** with milestone releases to prevent fraud and delays  
- **DAO-driven dispute resolution** for fair, transparent arbitration without intermediaries  
- **Reputation system** using NFTs or tokens to build trust and reward reliable users  
- **Token incentives** for completing projects, referring users, or participating in governance  
- **Integration with oracles** for verifying milestones (e.g., via external APIs for proof of work)  
- **Secure data sharing** through encrypted on-chain metadata for project files and communications  

---

## Smart Contracts

### Job Marketplace Contract
- Post jobs with details like description, budget, and deadlines
- Allow freelancers to bid with proposed terms and timelines
- Match and initiate contracts via on-chain agreements
- Track job status updates (e.g., accepted, in-progress, completed)

### Escrow Payment Contract
- Hold client funds in escrow upon job acceptance
- Release payments automatically upon milestone verification (via oracle or mutual agreement)
- Handle refunds or partial releases in case of cancellations
- Integrate with stablecoins or STX for low-fee transactions

### Dispute Resolution DAO Contract
- Initiate disputes with evidence submission (on-chain hashes or links)
- Token holders vote on resolutions with weighted governance
- Enforce outcomes automatically (e.g., release/return funds)
- Quorum requirements and time-bound voting periods to ensure efficiency

### Reputation and Rewards Contract
- Mint reputation NFTs or tokens based on successful job completions
- Distribute rewards for positive reviews, referrals, or governance participation
- Penalize bad actors with reputation deductions or token burns
- Queryable reputation scores for users to build trust in the marketplace

---

## Installation

1. Install [Clarinet CLI](https://docs.hiro.so/clarinet/getting-started)
2. Clone this repository:
   ```bash
   git clone https://github.com/yourusername/decentralwork.git
   ```
3. Run tests:
    ```bash
    clarinet test
    ```
4. Deploy contracts:
    ```bash
    clarinet deploy
    ```

---

## Usage

Each smart contract operates independently but integrates with others for a complete freelance experience. For example, a client posts a job via the Job Marketplace Contract, funds are escrowed in the Escrow Payment Contract, and upon completion, rewards are distributed through the Reputation and Rewards Contract. Disputes are routed to the DAO for resolution.

Refer to individual contract documentation (in the `/contracts` folder) for function calls, parameters, and usage examples in Clarity.

---

## License

MIT License