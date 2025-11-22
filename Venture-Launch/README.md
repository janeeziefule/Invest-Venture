# Investment Crowdfunding Platform

A decentralized investment crowdfunding platform built on the Stacks blockchain that enables entrepreneurs to launch investment campaigns where backers contribute funds in exchange for projected returns on successful projects.

## Overview

This smart contract provides a complete crowdfunding solution with investor tracking, automated return distribution, and refund mechanisms for failed campaigns. The platform charges a 2.5% fee on all investments to sustain operations.

## Key Features

- Campaign creation with customizable funding goals and return rates
- Secure investment tracking for all backers
- Automated refund system for campaigns that don't meet their goals
- Return distribution mechanism for successful projects
- Investor reputation system based on platform activity
- Platform fee collection for sustainability
- Emergency controls for problematic campaigns

## Contract Constants

- **Platform Fee**: 2.5% (250 basis points)
- **Maximum Campaign ID**: 1,000,000
- **Minimum Title Length**: 1 character
- **Minimum Description Length**: 10 characters

## Core Functions

### Campaign Management

#### create-campaign
Creates a new investment campaign.

**Parameters:**
- `title` (string-ascii 100): Campaign title
- `description` (string-ascii 500): Detailed project description
- `goal` (uint): Funding goal in microSTX
- `deadline-height` (uint): Block height when campaign ends
- `minimum-contribution` (uint): Minimum investment amount
- `expected-returns` (uint): Return rate in basis points (max 10000 = 100%)

**Returns:** Campaign ID

**Requirements:**
- Title must meet minimum length
- Description must be at least 10 characters
- Goal must be greater than zero
- Deadline must be in the future
- Expected returns cannot exceed 100%

#### withdraw-funds
Allows campaign creator to withdraw raised funds after reaching the goal.

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Amount withdrawn

**Requirements:**
- Caller must be campaign creator
- Campaign must have reached funding goal
- Campaign must still be active

### Investment Operations

#### invest
Contribute funds to an active campaign.

**Parameters:**
- `id` (uint): Campaign ID
- `amount` (uint): Investment amount in microSTX

**Returns:** Boolean success indicator

**Requirements:**
- Campaign must be active
- Deadline must not have passed
- Amount must meet minimum investment requirement
- Amount must be greater than zero

**Notes:**
- 2.5% platform fee is deducted from investment
- Creates or updates investment record
- Adds investor to campaign backer list if first investment
- Updates investor reputation score

#### claim-returns
Claim investment returns from a successful campaign.

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Amount of returns claimed

**Requirements:**
- Campaign creator must have enabled return distribution
- Investor must have an investment in the campaign
- Returns must not have been claimed already

#### claim-refund
Reclaim investment from a failed campaign.

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Refund amount

**Requirements:**
- Campaign deadline must have passed
- Campaign must not have reached funding goal
- Investment must not have been refunded already

### Return Distribution

#### distribute-returns
Enables investors to claim their returns (creator only).

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be campaign creator
- Campaign must be closed
- Returns must not have been distributed already

**Note:** This function only enables claims; actual payouts occur when investors call `claim-returns`.

### Account Management

#### register-account
Initialize or update user account and increase reputation score.

**Parameters:** None

**Returns:** Boolean success indicator

**Effect:** Increases reputation score by 10 points

### Administrative Functions

#### withdraw-platform-fees
Withdraw collected platform fees (owner only).

**Parameters:**
- `amount` (uint): Amount to withdraw

**Returns:** Amount withdrawn

**Requirements:**
- Caller must be contract owner
- Amount must not exceed collected fees
- Amount must be greater than zero

#### close-campaign
Emergency function to deactivate a problematic campaign (owner only).

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Boolean success indicator

**Requirements:**
- Caller must be contract owner
- Campaign must be active

## Read-Only Functions

### get-investor-profile
Retrieve investor account information.

**Parameters:**
- `address` (principal): Investor address

**Returns:** Investor profile containing:
- `total-invested`: Total amount invested across all campaigns
- `campaigns-launched`: Number of campaigns created
- `reputation-score`: Platform reputation points
- `is-verified`: Verification status

### get-campaign-info
Retrieve complete campaign details.

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Campaign object or none if not found

### get-investment-details
Get specific investment information.

**Parameters:**
- `investor` (principal): Investor address
- `id` (uint): Campaign ID

**Returns:** Investment details or none if not found

### calculate-returns
Calculate expected returns for an investment amount.

**Parameters:**
- `id` (uint): Campaign ID
- `investment-amount` (uint): Investment amount

**Returns:** Calculated return amount

### is-goal-met
Check if campaign has reached its funding goal.

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Boolean indicating if goal is met

### get-total-backers
Get the number of unique backers for a campaign.

**Parameters:**
- `id` (uint): Campaign ID

**Returns:** Number of backers

### get-platform-fees
Get total platform fees collected.

**Returns:** Total fees in microSTX

### get-next-id
Get the next available campaign ID.

**Returns:** Next campaign ID

## Data Structures

### Campaign Object
```
{
  creator: principal,
  title: string-ascii 100,
  description: string-ascii 500,
  funding-goal: uint,
  amount-raised: uint,
  deadline: uint,
  is-active: bool,
  goal-reached: bool,
  returns-distributed: bool,
  min-investment: uint,
  return-rate: uint,
  backer-count: uint
}
```

### Investment Object
```
{
  amount: uint,
  timestamp: uint,
  claimed: bool
}
```

### Investor Profile
```
{
  total-invested: uint,
  campaigns-launched: uint,
  reputation-score: uint,
  is-verified: bool
}
```

## Error Codes

- `u100`: Not authorized
- `u101`: Already exists
- `u102`: Not found
- `u103`: Insufficient funds
- `u104`: Campaign closed
- `u105`: Goal not reached
- `u106`: Already withdrawn/claimed
- `u107`: Invalid amount
- `u108`: Deadline passed
- `u109`: Deadline not reached
- `u110`: Zero amount
- `u111`: Invalid input
- `u112`: Invalid ID

## Workflow Examples

### Creating and Funding a Campaign

1. Creator calls `create-campaign` with project details
2. Investors call `invest` to contribute funds
3. If goal is reached before deadline, creator calls `withdraw-funds`
4. Creator later calls `distribute-returns` to enable payouts
5. Investors call `claim-returns` to receive their returns

### Failed Campaign Refund

1. Campaign deadline passes without reaching funding goal
2. Investors call `claim-refund` to recover their investments

## Security Considerations

- All fund transfers are handled through the contract
- Investment records prevent double-claiming
- Campaign creators can only withdraw after reaching goals
- Refunds are only available for failed campaigns after deadline
- Platform fees are collected automatically on investments
- Emergency close function available for owner intervention

## Reputation System

Users earn reputation points through platform activity:
- Account registration: +10 points
- Creating a campaign: +20 points
- Making an investment: +5 points