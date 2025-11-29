# Terraform Configuration
terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
      configuration_aliases = [aws.secondary]
    }
  }
}

# Local Values for Resource Naming and Tagging
locals {
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = merge(var.tags, {
    Environment   = var.environment
    Project       = var.project_name
    Module        = "dr-security"
    ManagedBy     = "terraform"
    LastModified  = timestamp()
  })

  # Security group configurations
  security_groups = {
    frontend = {
      name_suffix = "frontend"
      description = "Security group for frontend tier (ALB)"
      ingress_rules = [
        {
          description = "HTTP"
          from_port   = 80
          to_port     = 80
          protocol    = "tcp"
          cidr_blocks = var.web_allowed_cidr_blocks
        },
        {
          description = "HTTPS"
          from_port   = 443
          to_port     = 443
          protocol    = "tcp"
          cidr_blocks = var.web_allowed_cidr_blocks
        }
      ]
      egress_rules = [
        {
          description = "To application tier"
          from_port   = 8080
          to_port     = 8080
          protocol    = "tcp"
          cidr_blocks = [var.vpc_cidr_block]
        }
      ]
    }

    application = {
      name_suffix = "application"
      description = "Security group for application tier"
      ingress_rules = [
        {
          description = "From frontend tier"
          from_port   = 8080
          to_port     = 8080
          protocol    = "tcp"
          cidr_blocks = [var.vpc_cidr_block]
        }
      ]
      egress_rules = [
        {
          description = "To database"
          from_port   = var.aurora_port
          to_port     = var.aurora_port
          protocol    = "tcp"
          cidr_blocks = [var.vpc_cidr_block]
        },
        {
          description = "HTTPS outbound for API calls"
          from_port   = 443
          to_port     = 443
          protocol    = "tcp"
          cidr_blocks = ["0.0.0.0/0"]
        },
        {
          description = "HTTP outbound for updates"
          from_port   = 80
          to_port     = 80
          protocol    = "tcp"
          cidr_blocks = ["0.0.0.0/0"]
        }
      ]
    }

    database = {
      name_suffix = "database"
      description = "Security group for Aurora database"
      ingress_rules = [
        {
          description = "From application tier"
          from_port   = var.aurora_port
          to_port     = var.aurora_port
          protocol    = "tcp"
          cidr_blocks = [var.vpc_cidr_block]
        }
      ]
      egress_rules = []
    }

    lambda = {
      name_suffix = "lambda"
      description = "Security group for Lambda functions"
      ingress_rules = []
      egress_rules = [
        {
          description = "HTTPS outbound for AWS API calls"
          from_port   = 443
          to_port     = 443
          protocol    = "tcp"
          cidr_blocks = ["0.0.0.0/0"]
        },
        {
          description = "To database for backup testing"
          from_port   = var.aurora_port
          to_port     = var.aurora_port
          protocol    = "tcp"
          cidr_blocks = [var.vpc_cidr_block]
        }
      ]
    }
  }

  # Add SSH access if enabled
  application_ingress_with_ssh = var.allow_ssh_access ? concat(
    local.security_groups.application.ingress_rules,
    [
      {
        description = "SSH access"
        from_port   = 22
        to_port     = 22
        protocol    = "tcp"
        cidr_blocks = var.ssh_allowed_cidr_blocks
      }
    ]
  ) : local.security_groups.application.ingress_rules
}

# Data Sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_caller_identity" "secondary" {
  provider = aws.secondary
}

data "aws_region" "secondary" {
  provider = aws.secondary
}

# KMS Keys for Encryption
resource "aws_kms_key" "security" {
  description             = "KMS key for ${local.name_prefix} security services encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
      },
      {
        Sid    = "Allow S3 Service"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-key"
  })
}

resource "aws_kms_alias" "security" {
  name          = "alias/${local.name_prefix}-security"
  target_key_id = aws_kms_key.security.key_id
}

# Secondary Region KMS Key
resource "aws_kms_key" "security_secondary" {
  provider                = aws.secondary
  description             = "KMS key for ${local.name_prefix} security services encryption (secondary region)"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.secondary.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.secondary.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-key-secondary"
  })
}

resource "aws_kms_alias" "security_secondary" {
  provider      = aws.secondary
  name          = "alias/${local.name_prefix}-security-secondary"
  target_key_id = aws_kms_key.security_secondary.key_id
}

# SNS Topic for Security Notifications
resource "aws_sns_topic" "security_alerts" {
  name              = "${local.name_prefix}-security-alerts"
  kms_master_key_id = aws_kms_key.security.arn

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-alerts"
  })
}

resource "aws_sns_topic_subscription" "security_email" {
  topic_arn = aws_sns_topic.security_alerts.arn
  protocol  = "email"
  endpoint  = var.notification_email
}

# Secondary Region SNS Topic
resource "aws_sns_topic" "security_alerts_secondary" {
  provider          = aws.secondary
  name              = "${local.name_prefix}-security-alerts-secondary"
  kms_master_key_id = aws_kms_key.security_secondary.arn

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-alerts-secondary"
  })
}

resource "aws_sns_topic_subscription" "security_email_secondary" {
  provider  = aws.secondary
  topic_arn = aws_sns_topic.security_alerts_secondary.arn
  protocol  = "email"
  endpoint  = var.notification_email
}

# VPC Flow Logs
resource "aws_flow_log" "vpc_flow_log" {
  count = var.enable_flow_logs ? 1 : 0

  iam_role_arn    = aws_iam_role.flow_log[0].arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs[0].arn
  traffic_type    = "ALL"
  vpc_id          = var.vpc_id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-vpc-flow-logs"
  })
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  count = var.enable_flow_logs ? 1 : 0

  name              = "/aws/vpc/${local.name_prefix}-flow-logs"
  retention_in_days = var.cloudwatch_log_retention_days
  kms_key_id        = aws_kms_key.security.arn

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-vpc-flow-logs"
  })
}

resource "aws_iam_role" "flow_log" {
  count = var.enable_flow_logs ? 1 : 0

  name = "${local.name_prefix}-flow-log-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-flow-log-role"
  })
}

resource "aws_iam_role_policy" "flow_log" {
  count = var.enable_flow_logs ? 1 : 0

  name = "${local.name_prefix}-flow-log-policy"
  role = aws_iam_role.flow_log[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "*"
      }
    ]
  })
}