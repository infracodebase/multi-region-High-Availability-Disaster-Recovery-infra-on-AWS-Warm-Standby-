# Core Configuration Variables
variable "project_name" {
  type        = string
  description = "Name of the project for resource naming and tagging"

  validation {
    condition     = length(var.project_name) <= 32 && can(regex("^[a-zA-Z][a-zA-Z0-9-]*$", var.project_name))
    error_message = "Project name must be 32 characters or less and start with a letter, containing only letters, numbers, and hyphens."
  }
}

variable "environment" {
  type        = string
  description = "Environment name (e.g., production, staging, development)"
  default     = "production"

  validation {
    condition     = contains(["production", "staging", "development", "test"], var.environment)
    error_message = "Environment must be one of: production, staging, development, test."
  }
}

variable "primary_region" {
  type        = string
  description = "Primary AWS region for resources"
  default     = "us-east-1"
}

variable "secondary_region" {
  type        = string
  description = "Secondary AWS region for disaster recovery"
  default     = "us-west-2"
}

# VPC Configuration Variables
variable "vpc_id" {
  type        = string
  description = "ID of the VPC where resources will be created"
}

variable "vpc_cidr_block" {
  type        = string
  description = "CIDR block of the VPC for security group rules"

  validation {
    condition     = can(cidrhost(var.vpc_cidr_block, 0))
    error_message = "VPC CIDR block must be a valid CIDR notation."
  }
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "List of private subnet IDs for application tier"

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "At least 2 private subnets are required for high availability."
  }
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "List of public subnet IDs for ALB"

  validation {
    condition     = length(var.public_subnet_ids) >= 2
    error_message = "At least 2 public subnets are required for high availability."
  }
}

variable "database_subnet_ids" {
  type        = list(string)
  description = "List of database subnet IDs for Aurora cluster"

  validation {
    condition     = length(var.database_subnet_ids) >= 2
    error_message = "At least 2 database subnets are required for Aurora cluster."
  }
}

# Aurora Configuration Variables
variable "aurora_cluster_identifier" {
  type        = string
  description = "Aurora cluster identifier for backup testing"
}

variable "aurora_cluster_endpoint" {
  type        = string
  description = "Aurora cluster endpoint for connectivity validation"
}

variable "aurora_port" {
  type        = number
  description = "Port number for Aurora database connections"
  default     = 3306
}

# Notification Configuration
variable "notification_email" {
  type        = string
  description = "Email address for security notifications"

  validation {
    condition     = can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.notification_email))
    error_message = "Notification email must be a valid email address."
  }
}

variable "slack_webhook_url" {
  type        = string
  description = "Slack webhook URL for notifications (optional)"
  default     = ""
  sensitive   = true
}

# Compliance Standards Configuration
variable "enable_cis_standard" {
  type        = bool
  description = "Enable CIS AWS Foundations Benchmark standard in Security Hub"
  default     = true
}

variable "enable_nist_standard" {
  type        = bool
  description = "Enable NIST Cybersecurity Framework standard in Security Hub"
  default     = true
}

variable "enable_pci_dss_standard" {
  type        = bool
  description = "Enable PCI DSS standard in Security Hub"
  default     = false
}

variable "enable_aws_foundational_standard" {
  type        = bool
  description = "Enable AWS Foundational Security Best Practices standard"
  default     = true
}

# Feature Toggle Variables
variable "enable_backup_testing" {
  type        = bool
  description = "Enable automated backup testing with Lambda"
  default     = true
}

variable "enable_guardduty" {
  type        = bool
  description = "Enable GuardDuty threat detection"
  default     = true
}

variable "enable_security_hub" {
  type        = bool
  description = "Enable Security Hub for centralized security findings"
  default     = true
}

variable "enable_flow_logs" {
  type        = bool
  description = "Enable VPC Flow Logs for network monitoring"
  default     = true
}

variable "enable_config" {
  type        = bool
  description = "Enable AWS Config for resource compliance monitoring"
  default     = true
}

variable "enable_inspector" {
  type        = bool
  description = "Enable Amazon Inspector for vulnerability assessments"
  default     = false
}

# Backup Testing Configuration
variable "backup_testing_schedule" {
  type        = string
  description = "EventBridge schedule expression for backup testing (e.g., 'rate(7 days)')"
  default     = "rate(7 days)"
}

variable "backup_test_retention_days" {
  type        = number
  description = "Number of days to retain backup test reports"
  default     = 90

  validation {
    condition     = var.backup_test_retention_days >= 7 && var.backup_test_retention_days <= 365
    error_message = "Backup test retention must be between 7 and 365 days."
  }
}

# Security Configuration
variable "allow_ssh_access" {
  type        = bool
  description = "Allow SSH access to EC2 instances (not recommended for production)"
  default     = false
}

variable "ssh_allowed_cidr_blocks" {
  type        = list(string)
  description = "CIDR blocks allowed for SSH access (only used if allow_ssh_access is true)"
  default     = []

  validation {
    condition = alltrue([
      for cidr in var.ssh_allowed_cidr_blocks : can(cidrhost(cidr, 0))
    ])
    error_message = "All SSH allowed CIDR blocks must be valid CIDR notation."
  }
}

variable "web_allowed_cidr_blocks" {
  type        = list(string)
  description = "CIDR blocks allowed for web access to ALB"
  default     = ["0.0.0.0/0"]
}

# GuardDuty Configuration
variable "guardduty_finding_publishing_frequency" {
  type        = string
  description = "Frequency of GuardDuty findings publication"
  default     = "SIX_HOURS"

  validation {
    condition     = contains(["FIFTEEN_MINUTES", "ONE_HOUR", "SIX_HOURS"], var.guardduty_finding_publishing_frequency)
    error_message = "GuardDuty publishing frequency must be one of: FIFTEEN_MINUTES, ONE_HOUR, SIX_HOURS."
  }
}

variable "guardduty_enable_malware_protection" {
  type        = bool
  description = "Enable GuardDuty Malware Protection"
  default     = true
}

variable "guardduty_enable_kubernetes_protection" {
  type        = bool
  description = "Enable GuardDuty Kubernetes Protection"
  default     = false
}

# Monitoring Configuration
variable "cloudwatch_log_retention_days" {
  type        = number
  description = "Number of days to retain CloudWatch logs"
  default     = 365

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653], var.cloudwatch_log_retention_days)
    error_message = "CloudWatch log retention must be one of the valid retention periods."
  }
}

variable "alarm_evaluation_periods" {
  type        = number
  description = "Number of periods for CloudWatch alarm evaluation"
  default     = 2

  validation {
    condition     = var.alarm_evaluation_periods >= 1 && var.alarm_evaluation_periods <= 10
    error_message = "Alarm evaluation periods must be between 1 and 10."
  }
}

# Cost Optimization
variable "use_spot_instances_for_testing" {
  type        = bool
  description = "Use Spot instances for non-critical testing workloads"
  default     = false
}

variable "enable_cost_optimization_policies" {
  type        = bool
  description = "Enable cost optimization policies and alarms"
  default     = true
}

# Tagging
variable "tags" {
  type        = map(string)
  description = "Additional tags to apply to all resources"
  default     = {}

  validation {
    condition     = length(var.tags) <= 50
    error_message = "Maximum of 50 additional tags allowed."
  }
}

variable "required_tags" {
  type        = list(string)
  description = "List of required tag keys for compliance"
  default     = ["Environment", "Owner", "CostCenter"]
}