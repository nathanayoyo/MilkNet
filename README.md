## Features

### Core Functionality
- **Farmer Registration**: Register dairy farmers with their farm details
- **Production Recording**: Log daily milk production with quality metrics
- **Batch Tracking**: Track milk batches from farm to processing
- **Quality Assurance**: Record and verify milk quality parameters
- **Payment Distribution**: Calculate and distribute payments based on production and quality

### Key Benefits
- **Transparency**: All production data is immutably recorded on blockchain
- **Traceability**: Complete tracking from farm to consumer
- **Fair Compensation**: Automated payment calculation based on quality and quantity
- **Quality Control**: Systematic quality monitoring and reporting
- **Cooperative Management**: Decentralized governance for dairy cooperatives

## Smart Contract Architecture

### Main Contract: `milk-tracker.clar`
The primary contract manages all milk production tracking functionality including:

- Farmer registration and management
- Production recording and validation
- Batch creation and tracking
- Quality assessment and grading
- Payment calculation and distribution

## Data Structures

### Farmer Profile
- Farm ID and owner principal
- Farm location and capacity
- Registration timestamp
- Total production metrics

### Production Record
- Daily milk quantity (liters)
- Fat content percentage
- Protein content percentage
- Somatic cell count
- Temperature and collection time

### Batch Information
- Batch ID and source farms
- Total quantity and average quality
- Processing status
- Distribution tracking

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js for testing
- Stacks wallet for deployment

### Installation
```bash
git clone <repository-url>
cd MilkNet
npm install
```

### Development
```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Start local blockchain
clarinet integrate
```

## Usage Examples

### Register a Farmer
```clarity
(contract-call? .milk-tracker register-farmer 
  "Sunny Acres Farm" 
  "Rural County, State" 
  u1000)  ;; 1000L daily capacity
```

### Record Production
```clarity
(contract-call? .milk-tracker record-production
  u1
  u750    ;; 750 liters
  u380    ;; 3.8% fat content
  u320    ;; 3.2% protein
  u150000 ;; somatic cell count
  u4)     ;; temperature (°C)
```

### Create Batch
```clarity
(contract-call? .milk-tracker create-batch
  (list u1 u2 u3)  ;; farm IDs
  "2024-01-15")     ;; batch date
```

## Quality Standards

The system enforces industry-standard milk quality parameters:
- **Fat Content**: 3.0% - 5.0%
- **Protein Content**: 2.8% - 4.0%
- **Somatic Cell Count**: < 400,000 cells/mL
- **Temperature**: 0°C - 4°C

Quality grades affect payment rates:
- **Premium**: Meets all standards with optimal ranges
- **Standard**: Meets basic requirements
- **Below Standard**: Requires processing or rejection

## Testing

The project includes comprehensive tests covering:
- Farmer registration workflows
- Production recording validation
- Batch creation and tracking
- Quality assessment logic
- Payment calculation accuracy

```bash
npm run test
```

## Deployment

### Testnet Deployment
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run all tests and ensure they pass
6. Submit a pull request

## Security Considerations

- All production data is validated before storage
- Access controls prevent unauthorized modifications
- Quality thresholds are enforced automatically
- Payment calculations are transparent and auditable

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions or support:
- Create an issue in the GitHub repository
- Contact the development team
- Check the documentation wiki

## Roadmap

- [ ] Integration with IoT sensors for automatic data collection
- [ ] Mobile app for farmers
- [ ] Advanced analytics dashboard
- [ ] Integration with payment systems
- [ ] Multi-cooperative support