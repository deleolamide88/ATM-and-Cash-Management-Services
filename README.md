# ATM and Cash Management Services

A comprehensive blockchain-based ATM and cash management system built with Clarity smart contracts on the Stacks blockchain.

## Overview

This system provides a decentralized solution for managing ATM operations, cash replenishment, transaction fees, fraud detection, and accessibility services. The platform ensures transparency, security, and efficient coordination of ATM network operations.

## Features

### Core ATM Management
- **Location Management**: Track ATM locations, availability status, and operational hours
- **Service Coordination**: Manage network access and service availability
- **Operational Status**: Real-time monitoring of ATM functionality

### Cash Replenishment Services
- **Automated Scheduling**: Smart scheduling based on usage patterns and cash levels
- **Route Optimization**: Efficient cash delivery routing for multiple ATMs
- **Inventory Tracking**: Real-time cash level monitoring and alerts

### Transaction Fee Management
- **Dynamic Pricing**: Transparent and configurable fee structures
- **Network Coordination**: Cross-ATM network fee management
- **Revenue Distribution**: Automated fee collection and distribution

### Fraud Detection & Security
- **Pattern Analysis**: Monitor transaction patterns for suspicious activity
- **Security Alerts**: Real-time fraud detection and notification system
- **Risk Assessment**: Automated risk scoring for transactions

### Accessibility Services
- **Multilingual Support**: Interface localization for multiple languages
- **Accessibility Features**: Support for users with disabilities
- **Service Customization**: Personalized user experience options

## Smart Contracts

### 1. ATM Management Contract (`atm-management.clar`)
Handles core ATM operations including location registration, status updates, and service coordination.

### 2. Cash Replenishment Contract (`cash-replenishment.clar`)
Manages cash inventory, replenishment scheduling, and delivery coordination.

### 3. Transaction Fees Contract (`transaction-fees.clar`)
Implements dynamic fee structures and revenue distribution mechanisms.

### 4. Fraud Detection Contract (`fraud-detection.clar`)
Provides security monitoring, pattern analysis, and risk assessment capabilities.

### 5. Accessibility Service Contract (`accessibility-service.clar`)
Manages multilingual support and accessibility features for inclusive ATM services.

## Architecture

The system uses a modular architecture where each contract handles specific aspects of ATM operations:

\`\`\`
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│  ATM Management │    │ Cash Replenishment│    │Transaction Fees │
│                 │    │                  │    │                 │
└─────────────────┘    └──────────────────┘    └─────────────────┘
│                       │                       │
└───────────────────────┼───────────────────────┘
│
┌───────────────────────┼───────────────────────┐
│                       │                       │
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│ Fraud Detection │    │                  │    │ Accessibility   │
│                 │    │   Core System    │    │ Services        │
└─────────────────┘    └──────────────────┘    └─────────────────┘
\`\`\`

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) - For running tests
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/clarinet) - For blockchain interaction

### Installation

1. Clone the repository:
   \`\`\`bash
   git clone <repository-url>
   cd atm-cash-management-system
   \`\`\`

2. Install dependencies:
   \`\`\`bash
   npm install
   \`\`\`

3. Check contract syntax:
   \`\`\`bash
   clarinet check
   \`\`\`

4. Run tests:
   \`\`\`bash
   npm test
   \`\`\`

### Development

#### Running Tests
\`\`\`bash
# Run all tests
npm test

# Run tests in watch mode
npm run test:watch

# Run Clarinet tests
npm run clarinet:test
\`\`\`

#### Contract Development
\`\`\`bash
# Check contract syntax
npm run clarinet:check

# Open Clarinet console for testing
npm run clarinet:console
\`\`\`

## Usage Examples

### Registering an ATM
```clarity
(contract-call? .atm-management register-atm 
  "ATM001" 
  "123 Main St, City" 
  u100000 ;; initial cash amount
  true)    ;; operational status
