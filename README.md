# AI Prompt Compliance Overexplainer

A smart contract system designed to detect and flag instances where AI responses exceed requested token budgets and provide auto-summarization capabilities.

## Overview

This project implements two complementary smart contracts on the Stacks blockchain:

1. **verbosity-violation-detector** - Monitors AI responses and flags those that exceed desired token budgets
2. **tldr-autosummarizer** - Generates concise one-liner summaries for verbose responses

## Problem Statement

AI language models often provide responses that are significantly longer than requested or necessary. This system helps identify when responses violate verbosity constraints and provides automated summarization to extract the core answer.

## Architecture

### Contracts

#### verbosity-violation-detector
- Tracks response metadata (token count, requested budget)
- Flags violations when responses exceed budget thresholds
- Maintains violation history and statistics
- Provides query functions for compliance reporting

#### tldr-autosummarizer
- Stores concise summaries for verbose responses
- Links summaries to original response IDs
- Enables quick retrieval of key points
- Supports summary versioning and updates

## Features

- **Token Budget Monitoring**: Track actual vs. requested token usage
- **Violation Detection**: Automatic flagging of overexplained responses
- **Summary Generation**: Store and retrieve concise answer summaries
- **Historical Tracking**: Maintain records of all violations and summaries
- **Query Interface**: Rich API for retrieving compliance data

## Use Cases

- AI response quality assurance
- Token budget enforcement
- Response optimization analysis
- Compliance reporting
- User experience improvement

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for deployment
- Node.js for testing

### Installation

```bash
git clone https://github.com/yakubuahmad8426-max/AI-Prompt-Compliance-Overexplainer.git
cd AI-Prompt-Compliance-Overexplainer
clarinet check
```

### Testing

```bash
npm test
```

### Deployment

Deploy to testnet:
```bash
clarinet deployments apply -p deployments/default.testnet.yaml
```

## Contract Functions

### verbosity-violation-detector

**Write Functions:**
- `report-violation` - Report a new verbosity violation
- `update-threshold` - Modify violation threshold settings

**Read Functions:**
- `get-violation` - Retrieve specific violation details
- `get-violation-count` - Get total violations for an address
- `check-compliance` - Check if a response is compliant

### tldr-autosummarizer

**Write Functions:**
- `add-summary` - Store a new summary for a response
- `update-summary` - Update an existing summary

**Read Functions:**
- `get-summary` - Retrieve summary by response ID
- `get-summary-by-index` - Access summaries by index
- `has-summary` - Check if summary exists

## Development

Built with:
- Clarity smart contract language
- Clarinet development framework
- Stacks blockchain

## Security Considerations

- Contract owner controls for administrative functions
- Input validation on all public functions
- Safe arithmetic operations to prevent overflows
- Access control for sensitive operations

## Contributing

Contributions are welcome! Please ensure:
- All contracts pass `clarinet check`
- Tests are included for new features
- Code follows Clarity best practices

## License

MIT License

## Contact

GitHub: [@yakubuahmad8426-max](https://github.com/yakubuahmad8426-max)

## Acknowledgments

Built on Stacks blockchain for transparent and decentralized AI response quality management.
