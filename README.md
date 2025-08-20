# Cloud Migration and Infrastructure Management System

A comprehensive Clarity smart contract system for managing cloud workload migration, infrastructure monitoring, and governance on the Stacks blockchain.

## System Overview

This system provides a decentralized approach to cloud migration and infrastructure management through five interconnected smart contracts:

1. **Migration Planner** (`migration-planner.clar`) - Manages workload assessment and migration planning
2. **Performance Monitor** (`performance-monitor.clar`) - Tracks system performance and cost optimization
3. **SLA Manager** (`sla-manager.clar`) - Handles service level agreements and uptime reporting
4. **Security Governance** (`security-governance.clar`) - Manages security compliance and data governance
5. **Disaster Recovery** (`disaster-recovery.clar`) - Supports disaster recovery and business continuity planning

## Key Features

### Migration Planning
- Workload assessment and categorization
- Migration timeline management
- Resource allocation tracking
- Cost estimation and budgeting

### Performance Monitoring
- Real-time performance metrics collection
- Cost optimization recommendations
- Resource utilization tracking
- Performance threshold management

### Service Level Agreements
- SLA definition and management
- Uptime monitoring and reporting
- Performance guarantee tracking
- Penalty and reward calculations

### Security & Governance
- Compliance framework management
- Data governance policies
- Security audit trails
- Access control management

### Disaster Recovery
- Business continuity planning
- Backup and recovery procedures
- Failover management
- Recovery time objectives (RTO) tracking

## Contract Architecture

Each contract operates independently while maintaining data consistency through standardized data structures and validation patterns. The system uses native Clarity data types and functions without cross-contract dependencies.

### Data Types

- **Migration Plans**: Structured workload migration specifications
- **Performance Metrics**: System performance and cost data
- **SLA Definitions**: Service level agreement parameters
- **Security Policies**: Compliance and governance rules
- **Recovery Plans**: Disaster recovery configurations

## Getting Started

1. Install dependencies: `npm install`
2. Run tests: `npm test`
3. Deploy contracts using Clarinet: `clarinet deploy`

## Testing

The system includes comprehensive tests using Vitest covering:
- Contract deployment and initialization
- Core functionality validation
- Error handling and edge cases
- Data integrity and validation

## Configuration

- `Clarinet.toml` - Clarinet configuration for contract deployment
- `package.json` - Node.js dependencies and scripts
- Test files in `/tests` directory

## Usage Examples

### Creating a Migration Plan
```clarity
(contract-call? .migration-planner create-migration-plan 
  "web-app-migration" 
  u100 
  u30 
  u50000)
