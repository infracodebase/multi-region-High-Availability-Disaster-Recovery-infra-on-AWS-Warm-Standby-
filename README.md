# Enterprise-Grade Multi-Region Disaster Recovery Architecture

This repository contains production-ready Infrastructure as Code (IaC) implementations for a multi-region warm standby disaster recovery architecture on AWS. The codebase follows industry best practices for AWS, Terraform, and CloudFormation, with comprehensive security reviews and quality assurance.

## Architecture Overview

The solution implements a warm standby disaster recovery strategy with the following components:

- **Two AWS Regions**: Primary (us-east-1) and Secondary (us-west-2)
- **Aurora Global Database**: Asynchronous cross-region replication
- **Multi-tier Architecture**: Load balancers, frontend servers, and application servers
- **Auto Scaling**: Elastic scaling based on demand
- **DNS Failover**: Route 53 health checks and failover routing

## Directory Structure

```
.
├── terraform/                           # Terraform implementation
│   ├── providers.tf                     # Provider configuration
│   ├── variables.tf                     # Input variables
│   ├── networking.tf                    # VPC and networking resources
│   ├── security-groups.tf               # Security group definitions
│   ├── aurora-global.tf                 # Aurora Global Database
│   ├── load-balancers.tf                # Application Load Balancers
│   ├── auto-scaling.tf                  # Auto Scaling Groups and Launch Templates
│   ├── route53.tf                       # DNS failover configuration
│   ├── outputs.tf                       # Output values
│   ├── terraform.tfvars.example         # Example variables file
│   ├── cost-breakdown.md                # Terraform cost analysis
│   ├── main-dr-security.tf              # Security module implementation
│   ├── userdata/                        # EC2 user data scripts
│   │   ├── frontend.sh
│   │   └── application.sh
│   └── modules/                         # Reusable Terraform modules
│       └── dr-security/                 # Enterprise security module
│           ├── README.md                # Module documentation
│           ├── variables.tf             # Module variables with validation
│           ├── main.tf                  # Core module resources
│           ├── security-groups.tf       # Least-privilege security groups
│           ├── guardduty.tf             # Threat detection configuration
│           ├── security-hub.tf          # Compliance monitoring
│           ├── backup-testing.tf        # Automated backup validation
│           ├── outputs.tf               # Module outputs
│           └── lambda/                  # Lambda function code
│               └── backup_testing.py    # Backup testing automation
├── cloudformation/                      # CloudFormation implementation
│   ├── master-template.yaml             # Main template
│   ├── primary-region.yaml              # Primary region resources
│   ├── deploy.sh                        # Deployment script
│   └── cost-breakdown.md                # CloudFormation cost analysis
├── cost-comparison.md                   # Comprehensive cost comparison
├── .gitignore                          # Git ignore file
└── README.md                           # This file
```

## Prerequisites

### For Terraform
- Terraform >= 1.0
- AWS CLI configured with appropriate credentials
- Required IAM permissions for creating AWS resources

### For CloudFormation
- AWS CLI >= 2.0
- Bash shell (for deployment script)
- Required IAM permissions for creating AWS resources

## Deployment Instructions

### Terraform Deployment

1. **Navigate to Terraform directory**:
   ```bash
   cd terraform
   ```

2. **Initialize Terraform**:
   ```bash
   terraform init
   ```

3. **Review and customize variables**:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

4. **Plan the deployment**:
   ```bash
   terraform plan
   ```

5. **Deploy the infrastructure**:
   ```bash
   terraform apply
   ```

### CloudFormation Deployment

1. **Make deployment script executable**:
   ```bash
   chmod +x cloudformation/deploy.sh
   ```

2. **Deploy the infrastructure**:
   ```bash
   cd cloudformation
   ./deploy.sh deploy
   ```

3. **Check deployment status**:
   ```bash
   ./deploy.sh status
   ```

## Configuration

### Key Variables (Terraform)

| Variable | Default | Description |
|----------|---------|-------------|
| `primary_region` | `us-east-1` | Primary AWS region |
| `secondary_region` | `us-west-2` | Secondary AWS region for DR |
| `domain_name` | `example.com` | Domain name for the application |
| `vpc_cidr_primary` | `10.1.0.0/16` | CIDR block for primary VPC |
| `vpc_cidr_secondary` | `10.2.0.0/16` | CIDR block for secondary VPC |
| `db_master_username` | `admin` | Aurora master username |
| `db_master_password` | - | Aurora master password (required) |
| `min_capacity_primary` | `2` | Minimum instances in primary region |
| `min_capacity_secondary` | `1` | Minimum instances in secondary region (warm standby) |

## Code Quality & Security Standards

This codebase has undergone comprehensive code quality and security reviews, implementing industry best practices:

### AWS Best Practices Compliance
- **Security Hub CSPM Controls**: Implements 50+ security controls including encryption, access management, and monitoring
- **Well-Architected Framework**: Incorporates all six pillars (operational excellence, security, reliability, performance efficiency, cost optimization, sustainability)
- **OWASP Infrastructure Security**: Addresses the OWASP Top 10 Infrastructure Security Risks 2024

### Terraform Best Practices
- **Configuration Language Style Guide**: Follows HashiCorp's official style conventions
- **Module Development**: Uses Model Context Protocol (MCP) patterns for enhanced module structure
- **Input Validation**: Comprehensive validation rules for all variables
- **Version Pinning**: Controlled dependency management

### Security Controls
- **Encryption**: All data encrypted at rest and in transit using AWS KMS
- **Least Privilege**: IAM roles and security groups follow minimal access principles
- **Threat Detection**: AWS GuardDuty integration with automated alerting
- **Compliance Monitoring**: Security Hub with CIS, NIST, and PCI DSS standards
- **Access Control**: VPC endpoints, private subnets, and Network ACLs
- **Monitoring**: Comprehensive CloudWatch dashboards and alarms
- **Automated Testing**: Backup validation and disaster recovery testing

## Architecture Components

### Primary Region (Active)
- **VPC**: 10.1.0.0/16 with public, private, and database subnets
- **Aurora Cluster**: Primary cluster with 2 instances
- **Auto Scaling Groups**: 2-10 instances for frontend and application tiers
- **Application Load Balancer**: Internet-facing with health checks
- **Route 53**: Primary DNS record with health check

### Secondary Region (Warm Standby)
- **VPC**: 10.2.0.0/16 with public, private, and database subnets
- **Aurora Replica**: Read replica connected to global cluster
- **Auto Scaling Groups**: 1-8 instances (minimal running capacity)
- **Application Load Balancer**: Ready for traffic redirection
- **Route 53**: Secondary DNS record with health check

### Network Security

```
Internet → ALB (80,443) → Frontend (80,443) → Application (8080) → Aurora (3306)
```

- ALB accepts HTTP/HTTPS from internet
- Frontend servers only accept traffic from ALB
- Application servers only accept traffic from frontend servers
- Database only accepts connections from application servers

## Enterprise Security Module

The disaster recovery security module (`terraform/modules/dr-security/`) provides comprehensive security controls:

### Core Features
- **Multi-Region Security**: Consistent security posture across primary and secondary regions
- **Threat Detection**: GuardDuty with custom threat intelligence feeds
- **Compliance**: Security Hub with CIS, NIST, PCI DSS standards
- **Network Security**: Least-privilege security groups and Network ACLs
- **Encryption**: Customer-managed KMS keys for all resources
- **Automated Testing**: Lambda-based backup validation and disaster recovery testing

### Module Usage
```hcl
module "dr_security" {
  source = "./modules/dr-security"

  environment = "production"
  primary_region = "us-east-1"
  secondary_region = "us-west-2"

  notification_emails = ["security@company.com"]
  compliance_standards = ["cis", "nist", "pci"]

  vpc_id_primary = data.aws_vpc.primary.id
  vpc_id_secondary = data.aws_vpc.secondary.id
}
```

## Monitoring and Observability

- **CloudWatch**: Metrics and logs collection with custom dashboards
- **Security Hub**: Centralized security findings and compliance monitoring
- **GuardDuty**: Threat detection with automated response workflows
- **Route 53 Health Checks**: Application availability monitoring
- **ALB Access Logs**: Traffic analysis and troubleshooting
- **Performance Insights**: Database performance monitoring
- **SNS Notifications**: Real-time alerting for security events
- **Automated Reports**: Weekly backup testing and compliance reports

## Disaster Recovery Process

1. **Automatic Failover**: Route 53 health checks detect primary region failure
2. **DNS Routing**: Traffic automatically routes to secondary region
3. **Database Promotion**: Aurora read replica can be promoted to primary
4. **Scaling**: Auto Scaling Groups in secondary region scale up as needed

## Cost Optimization

- **Warm Standby**: Secondary region runs minimal instances (cost vs recovery time)
- **Reserved Instances**: Consider for predictable workloads
- **Aurora Serverless**: Option for non-production environments
- **S3 Storage Classes**: Use appropriate storage classes for backups

## Cost Analysis

Detailed cost breakdowns are available for both implementations:

- **[Terraform Cost Breakdown](./terraform/cost-breakdown.md)**: $1,466.34/month
- **[CloudFormation Cost Breakdown](./cloudformation/cost-breakdown.md)**: $1,469.84/month
- **[Comprehensive Cost Comparison](./cost-comparison.md)**: Side-by-side analysis

**Key Finding**: Terraform provides better value for multi-region DR architecture with only 0.24% cost difference and superior operational efficiency.

## Cleanup

### Terraform
```bash
cd terraform
terraform destroy
```

### CloudFormation
```bash
cd cloudformation
./deploy.sh cleanup
```

## Important Notes

### Aurora Global Database Limitations
- Cross-region setup requires manual coordination between regions
- CloudFormation has limited cross-region support for Aurora Global Database
- Consider using Terraform for easier multi-region management

### DNS Considerations
- Route 53 hosted zone must be configured with your domain registrar
- Health check endpoints must return HTTP 200 for healthy status
- TTL values affect failover timing

### Security Best Practices
- **Credential Management**: Use AWS Secrets Manager for sensitive data with automatic rotation
- **Access Control**: Implement least privilege IAM policies and regular access reviews
- **Compliance**: Enable AWS Config for configuration compliance monitoring
- **Encryption**: Use customer-managed KMS keys with automatic rotation
- **Network Security**: Implement VPC endpoints to avoid internet traffic
- **Monitoring**: Enable comprehensive logging and real-time threat detection
- **Testing**: Regular automated backup testing and disaster recovery drills
- **Documentation**: Maintain security runbooks and incident response procedures

## Troubleshooting

### Common Issues
1. **Health Check Failures**: Verify security groups allow health check traffic
2. **Aurora Connection Issues**: Check database security groups and endpoints
3. **Auto Scaling Problems**: Review launch template configurations and IAM roles
4. **DNS Resolution**: Verify Route 53 hosted zone delegation

### Debugging Commands
```bash
# Check Aurora cluster status
aws rds describe-db-clusters --region us-east-1

# Verify health check status
aws route53 get-health-check --health-check-id <health-check-id>

# Test ALB endpoints
curl -I http://<alb-dns-name>/health

# Check GuardDuty findings
aws guardduty list-findings --detector-id <detector-id> --region us-east-1

# Review Security Hub findings
aws securityhub get-findings --region us-east-1

# Test backup validation
aws lambda invoke --function-name backup-testing-function response.json
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.