# DR Security Module

A comprehensive Terraform module for implementing disaster recovery security controls following AWS Well-Architected Framework and security best practices.

## Features

- Multi-region security group configuration with least-privilege access
- GuardDuty threat detection across primary and DR regions
- Security Hub with multiple compliance standards (CIS, NIST, PCI DSS)
- Automated backup testing with Lambda functions
- VPC Flow Logs for network monitoring
- KMS encryption for all data at rest
- CloudWatch alarms and SNS notifications

## Usage

```hcl
module "dr_security" {
  source = "./modules/dr-security"

  project_name     = "warm-standby-dr"
  environment      = "production"
  primary_region   = "us-east-1"
  secondary_region = "us-west-2"

  # VPC Configuration
  vpc_id                = aws_vpc.main.id
  vpc_cidr_block       = "10.1.0.0/16"
  private_subnet_ids   = [aws_subnet.private_1.id, aws_subnet.private_2.id]
  public_subnet_ids    = [aws_subnet.public_1.id, aws_subnet.public_2.id]
  database_subnet_ids  = [aws_subnet.database_1.id, aws_subnet.database_2.id]

  # Aurora Configuration
  aurora_cluster_identifier = aws_rds_cluster.primary.id
  aurora_cluster_endpoint   = aws_rds_cluster.primary.endpoint

  # Notification Configuration
  notification_email = "security-team@company.com"

  # Compliance Standards
  enable_cis_standard     = true
  enable_nist_standard    = true
  enable_pci_dss_standard = false

  # Feature Toggles
  enable_backup_testing = true
  enable_guardduty     = true
  enable_security_hub  = true
  enable_flow_logs     = true

  tags = {
    Environment = "production"
    Purpose     = "disaster-recovery"
    Compliance  = "cis-nist"
  }
}
```

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5 |
| aws | >= 5.0 |

## Providers

| Name | Version |
|------|---------|
| aws | >= 5.0 |
| aws.secondary | >= 5.0 |

## Resources

This module creates the following resources:

### Security Groups
- Frontend tier security group (ALB access)
- Application tier security group (internal communication)
- Database tier security group (Aurora access)
- Lambda security group (backup testing)

### GuardDuty
- GuardDuty detectors in both regions
- Threat intelligence feeds
- Malware protection
- CloudWatch event rules for findings

### Security Hub
- Security Hub instances in both regions
- Compliance standards subscriptions
- Custom insights for security findings
- EventBridge rules for automated responses

### Backup Testing
- Lambda function for automated backup validation
- EventBridge schedule for weekly testing
- S3 bucket for test reports
- CloudWatch alarms for test failures

### Encryption
- Customer-managed KMS keys
- S3 bucket encryption
- RDS encryption
- CloudWatch Logs encryption

### Monitoring
- VPC Flow Logs
- CloudWatch alarms
- SNS topics for notifications
- CloudWatch dashboards

## Outputs

| Name | Description |
|------|-------------|
| security_groups | Map of created security groups |
| guardduty_detector_ids | GuardDuty detector IDs in both regions |
| security_hub_account_ids | Security Hub account IDs in both regions |
| kms_key_ids | KMS key IDs for encryption |
| backup_testing_lambda_arn | ARN of the backup testing Lambda function |
| sns_topic_arns | SNS topic ARNs for notifications |
| s3_bucket_names | S3 bucket names for logs and reports |

## Compliance

This module helps achieve compliance with:

- CIS Amazon Web Services Foundations Benchmark v1.4.0
- NIST Cybersecurity Framework
- AWS Foundational Security Best Practices
- PCI DSS (optional)
- SOC 2 Type II

## Security Controls

### Critical Severity (CRITICAL)
- Prohibit public access for RDS instances and snapshots
- Block public access for S3 buckets
- Remove root user access keys
- Enable MFA for root user

### High Severity (HIGH)
- Configure EC2 instances to use IMDSv2
- Avoid public IPv4 addresses for EC2 instances
- Implement least-privilege security groups
- Enable GuardDuty threat detection

### Medium Severity (MEDIUM)
- Enable encryption at rest for all data stores
- Configure VPC Flow Logs
- Enable CloudTrail with encryption
- Implement backup testing automation

### Low Severity (LOW)
- Configure resource tagging standards
- Enable detailed monitoring
- Set up CloudWatch dashboards

## License

This module is released under the MIT License.