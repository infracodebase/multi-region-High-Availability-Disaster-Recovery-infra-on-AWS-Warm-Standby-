# Example Usage of the DR Security Module
# This demonstrates how to use the modular approach with the Terraform MCP best practices

# Provider Configuration for Multi-Region Setup
provider "aws" {
  alias  = "primary"
  region = var.primary_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Module      = "dr-security-example"
    }
  }
}

provider "aws" {
  alias  = "secondary"
  region = var.secondary_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Module      = "dr-security-example"
    }
  }
}

# Data Sources for Existing Infrastructure
data "aws_vpc" "main" {
  provider = aws.primary

  filter {
    name   = "tag:Name"
    values = ["${var.project_name}-vpc"]
  }
}

data "aws_subnets" "private" {
  provider = aws.primary

  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  filter {
    name   = "tag:Tier"
    values = ["private"]
  }
}

data "aws_subnets" "public" {
  provider = aws.primary

  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  filter {
    name   = "tag:Tier"
    values = ["public"]
  }
}

data "aws_subnets" "database" {
  provider = aws.primary

  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  filter {
    name   = "tag:Tier"
    values = ["database"]
  }
}

data "aws_rds_cluster" "primary" {
  provider           = aws.primary
  cluster_identifier = "${var.project_name}-primary"
}

# Local Values for Module Configuration
locals {
  # Common configuration
  notification_email = var.notification_email != "" ? var.notification_email : "security-team@${var.domain_name}"

  # Feature toggles based on environment
  enable_features = {
    guardduty        = var.environment == "production" ? true : var.enable_guardduty
    security_hub     = var.environment == "production" ? true : var.enable_security_hub
    backup_testing   = var.environment == "production" ? true : var.enable_backup_testing
    flow_logs        = true
    config          = var.environment == "production" ? true : var.enable_config
    inspector       = var.enable_inspector
  }

  # Compliance standards based on requirements
  compliance_standards = {
    cis_standard              = var.compliance_requirements.cis_required
    nist_standard            = var.compliance_requirements.nist_required
    pci_dss_standard         = var.compliance_requirements.pci_dss_required
    aws_foundational_standard = true
  }

  # Schedule for backup testing
  backup_schedule = var.environment == "production" ? "rate(7 days)" : "rate(30 days)"
}

# DR Security Module Implementation
module "dr_security" {
  source = "./modules/dr-security"

  # Use secondary provider for multi-region resources
  providers = {
    aws.secondary = aws.secondary
  }

  # Core Configuration
  project_name     = var.project_name
  environment      = var.environment
  primary_region   = var.primary_region
  secondary_region = var.secondary_region

  # VPC Configuration
  vpc_id                = data.aws_vpc.main.id
  vpc_cidr_block       = data.aws_vpc.main.cidr_block
  private_subnet_ids   = data.aws_subnets.private.ids
  public_subnet_ids    = data.aws_subnets.public.ids
  database_subnet_ids  = data.aws_subnets.database.ids

  # Aurora Configuration
  aurora_cluster_identifier = data.aws_rds_cluster.primary.cluster_identifier
  aurora_cluster_endpoint   = data.aws_rds_cluster.primary.endpoint
  aurora_port              = data.aws_rds_cluster.primary.port

  # Notification Configuration
  notification_email  = local.notification_email
  slack_webhook_url   = var.slack_webhook_url

  # Compliance Standards
  enable_cis_standard              = local.compliance_standards.cis_standard
  enable_nist_standard            = local.compliance_standards.nist_standard
  enable_pci_dss_standard         = local.compliance_standards.pci_dss_standard
  enable_aws_foundational_standard = local.compliance_standards.aws_foundational_standard

  # Feature Toggles
  enable_backup_testing = local.enable_features.backup_testing
  enable_guardduty     = local.enable_features.guardduty
  enable_security_hub  = local.enable_features.security_hub
  enable_flow_logs     = local.enable_features.flow_logs
  enable_config        = local.enable_features.config
  enable_inspector     = local.enable_features.inspector

  # Security Configuration
  allow_ssh_access         = var.environment != "production" ? var.allow_ssh_access : false
  ssh_allowed_cidr_blocks  = var.ssh_allowed_cidr_blocks
  web_allowed_cidr_blocks  = var.web_allowed_cidr_blocks

  # Backup Testing Configuration
  backup_testing_schedule     = local.backup_schedule
  backup_test_retention_days  = var.backup_test_retention_days

  # GuardDuty Configuration
  guardduty_finding_publishing_frequency = var.guardduty_publishing_frequency
  guardduty_enable_malware_protection   = local.enable_features.guardduty
  guardduty_enable_kubernetes_protection = var.enable_kubernetes_protection

  # Monitoring Configuration
  cloudwatch_log_retention_days = var.cloudwatch_log_retention_days
  alarm_evaluation_periods     = var.alarm_evaluation_periods

  # Cost Optimization
  use_spot_instances_for_testing     = var.use_spot_instances_for_testing
  enable_cost_optimization_policies  = var.enable_cost_optimization_policies

  # Tagging
  tags = {
    Owner           = var.owner
    CostCenter      = var.cost_center
    Project         = var.project_name
    Environment     = var.environment
    Compliance      = join(",", [for k, v in local.compliance_standards : k if v])
    BackupSchedule  = local.backup_schedule
    SecurityLevel   = var.environment == "production" ? "high" : "medium"
    DataClass      = var.data_classification
    LastReviewed   = formatdate("YYYY-MM-DD", timestamp())
  }

  # Required tags for compliance
  required_tags = var.required_tags
}

# Integration with existing Aurora cluster security groups
resource "aws_security_group_rule" "aurora_from_dr_security" {
  provider = aws.primary

  type                     = "ingress"
  from_port               = data.aws_rds_cluster.primary.port
  to_port                 = data.aws_rds_cluster.primary.port
  protocol                = "tcp"
  source_security_group_id = module.dr_security.security_group_ids["application"]
  security_group_id       = data.aws_rds_cluster.primary.vpc_security_group_ids[0]
  description             = "Allow access from DR security application tier"
}

# Output the module results for integration with other configurations
output "dr_security_configuration" {
  description = "Configuration details from the DR security module"
  value = {
    security_groups           = module.dr_security.security_groups
    kms_key_arns             = module.dr_security.kms_key_arns
    sns_topic_arns           = module.dr_security.sns_topic_arns
    guardduty_detector_ids   = module.dr_security.guardduty_detector_ids
    security_hub_account_ids = module.dr_security.security_hub_account_ids
    backup_testing_config   = module.dr_security.backup_testing_configuration
    vpc_endpoints            = module.dr_security.vpc_endpoints
    compliance_enabled       = module.dr_security.compliance_standards_enabled
  }
  sensitive = false
}

# Example: Use security groups in other resources
resource "aws_instance" "web" {
  count = var.enable_web_instances ? 2 : 0

  ami           = var.web_ami_id
  instance_type = var.web_instance_type
  subnet_id     = element(data.aws_subnets.private.ids, count.index)

  vpc_security_group_ids = [
    module.dr_security.security_group_ids["application"]
  ]

  user_data = base64encode(templatefile("${path.module}/scripts/user_data.sh", {
    region = var.primary_region
  }))

  metadata_options {
    http_endpoint               = "enabled"
    http_put_response_hop_limit = 1
    http_tokens                = "required"  # IMDSv2
    instance_metadata_tags     = "enabled"
  }

  root_block_device {
    encrypted = true
    kms_key_id = module.dr_security.kms_key_arns.primary
  }

  tags = merge(
    module.dr_security.common_tags_applied,
    {
      Name = "${var.project_name}-web-${count.index + 1}"
      Tier = "application"
    }
  )
}

# Example: Create ALB with security groups from the module
resource "aws_lb" "main" {
  count = var.enable_alb ? 1 : 0

  name               = "${var.project_name}-main-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [module.dr_security.security_group_ids["frontend"]]
  subnets           = data.aws_subnets.public.ids

  enable_deletion_protection = var.environment == "production" ? true : false
  enable_http2              = true
  drop_invalid_header_fields = true

  access_logs {
    bucket  = var.alb_access_logs_bucket
    prefix  = "${var.project_name}-alb"
    enabled = var.enable_alb_access_logs
  }

  tags = merge(
    module.dr_security.common_tags_applied,
    {
      Name = "${var.project_name}-main-alb"
      Tier = "frontend"
    }
  )
}

# Example: CloudWatch dashboard integration
resource "aws_cloudwatch_dashboard" "security_overview" {
  dashboard_name = "${var.project_name}-security-overview"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "text"
        x      = 0
        y      = 0
        width  = 24
        height = 2
        properties = {
          markdown = "# ${var.project_name} Security Dashboard\n\nThis dashboard provides an overview of security metrics and compliance status for the disaster recovery architecture."
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 2
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/GuardDuty", "FindingCount", "DetectorId", try(module.dr_security.guardduty_detector_ids.primary, "")]
          ]
          view   = "timeSeries"
          stacked = false
          region = var.primary_region
          title  = "GuardDuty Findings"
          period = 300
        }
      },
      {
        type   = "metric"
        x      = 8
        y      = 2
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/SecurityHub", "Findings", "CompanyName", "AWS"]
          ]
          view   = "timeSeries"
          stacked = false
          region = var.primary_region
          title  = "Security Hub Findings"
          period = 300
        }
      },
      {
        type   = "metric"
        x      = 16
        y      = 2
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/Lambda", "Duration", "FunctionName", try(module.dr_security.backup_testing_lambda_function_name, "")],
            [".", "Errors", ".", "."],
            [".", "Invocations", ".", "."]
          ]
          view   = "timeSeries"
          stacked = false
          region = var.primary_region
          title  = "Backup Testing Metrics"
          period = 300
        }
      }
    ]
  })
}

# Example variables that would be defined in variables.tf
variable "project_name" {
  type        = string
  description = "Project name for resource naming"
}

variable "environment" {
  type        = string
  description = "Environment (production, staging, development)"
}

variable "primary_region" {
  type        = string
  description = "Primary AWS region"
  default     = "us-east-1"
}

variable "secondary_region" {
  type        = string
  description = "Secondary AWS region for DR"
  default     = "us-west-2"
}

variable "notification_email" {
  type        = string
  description = "Email for security notifications"
  default     = ""
}

variable "compliance_requirements" {
  type = object({
    cis_required     = bool
    nist_required    = bool
    pci_dss_required = bool
  })
  description = "Compliance requirements"
  default = {
    cis_required     = true
    nist_required    = true
    pci_dss_required = false
  }
}