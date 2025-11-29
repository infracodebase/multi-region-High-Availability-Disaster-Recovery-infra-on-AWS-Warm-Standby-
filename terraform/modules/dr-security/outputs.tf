# Outputs for the DR Security Module

# Security Groups
output "security_groups" {
  description = "Map of created security groups with their IDs and details"
  value = {
    for k, v in aws_security_group.security_groups : k => {
      id          = v.id
      name        = v.name
      description = v.description
      arn         = v.arn
    }
  }
}

output "security_group_ids" {
  description = "Map of security group names to IDs for easy reference"
  value = {
    for k, v in aws_security_group.security_groups : k => v.id
  }
}

output "vpc_endpoints_security_group_id" {
  description = "Security group ID for VPC endpoints"
  value       = aws_security_group.vpc_endpoints.id
}

# GuardDuty
output "guardduty_detector_ids" {
  description = "GuardDuty detector IDs in both regions"
  value = var.enable_guardduty ? {
    primary   = aws_guardduty_detector.primary[0].id
    secondary = aws_guardduty_detector.secondary[0].id
  } : {}
}

output "guardduty_threat_intel_bucket_names" {
  description = "S3 bucket names for GuardDuty threat intelligence"
  value = var.enable_guardduty ? {
    primary   = aws_s3_bucket.threat_intel[0].bucket
    secondary = aws_s3_bucket.threat_intel_secondary[0].bucket
  } : {}
}

# Security Hub
output "security_hub_account_ids" {
  description = "Security Hub account IDs in both regions"
  value = var.enable_security_hub ? {
    primary   = aws_securityhub_account.primary[0].id
    secondary = aws_securityhub_account.secondary[0].id
  } : {}
}

output "security_hub_insights" {
  description = "Custom Security Hub insights created"
  value = var.enable_security_hub ? {
    high_priority_findings_primary   = aws_securityhub_insight.high_priority_findings[0].name
    high_priority_findings_secondary = aws_securityhub_insight.high_priority_findings_secondary[0].name
    dr_resources_primary            = aws_securityhub_insight.dr_resources[0].name
    dr_resources_secondary          = aws_securityhub_insight.dr_resources_secondary[0].name
  } : {}
}

# KMS Keys
output "kms_key_ids" {
  description = "KMS key IDs for encryption in both regions"
  value = {
    primary   = aws_kms_key.security.key_id
    secondary = aws_kms_key.security_secondary.key_id
  }
}

output "kms_key_arns" {
  description = "KMS key ARNs for encryption in both regions"
  value = {
    primary   = aws_kms_key.security.arn
    secondary = aws_kms_key.security_secondary.arn
  }
}

output "kms_key_aliases" {
  description = "KMS key aliases for encryption in both regions"
  value = {
    primary   = aws_kms_alias.security.name
    secondary = aws_kms_alias.security_secondary.name
  }
}

# SNS Topics
output "sns_topic_arns" {
  description = "SNS topic ARNs for security notifications in both regions"
  value = {
    primary   = aws_sns_topic.security_alerts.arn
    secondary = aws_sns_topic.security_alerts_secondary.arn
  }
}

output "sns_topic_names" {
  description = "SNS topic names for security notifications in both regions"
  value = {
    primary   = aws_sns_topic.security_alerts.name
    secondary = aws_sns_topic.security_alerts_secondary.name
  }
}

# Backup Testing
output "backup_testing_lambda_arn" {
  description = "ARN of the backup testing Lambda function"
  value       = var.enable_backup_testing ? aws_lambda_function.backup_testing[0].arn : null
}

output "backup_testing_lambda_function_name" {
  description = "Name of the backup testing Lambda function"
  value       = var.enable_backup_testing ? aws_lambda_function.backup_testing[0].function_name : null
}

output "backup_testing_reports_bucket" {
  description = "S3 bucket name for backup testing reports"
  value       = var.enable_backup_testing ? aws_s3_bucket.backup_testing_reports[0].bucket : null
}

output "backup_testing_schedule_rule" {
  description = "EventBridge rule name for backup testing schedule"
  value       = var.enable_backup_testing ? aws_cloudwatch_event_rule.backup_testing_schedule[0].name : null
}

# VPC Flow Logs
output "vpc_flow_logs_group_name" {
  description = "CloudWatch log group name for VPC Flow Logs"
  value       = var.enable_flow_logs ? aws_cloudwatch_log_group.vpc_flow_logs[0].name : null
}

output "vpc_flow_logs_group_arn" {
  description = "CloudWatch log group ARN for VPC Flow Logs"
  value       = var.enable_flow_logs ? aws_cloudwatch_log_group.vpc_flow_logs[0].arn : null
}

output "vpc_flow_logs_role_arn" {
  description = "IAM role ARN for VPC Flow Logs"
  value       = var.enable_flow_logs ? aws_iam_role.flow_log[0].arn : null
}

# VPC Endpoints
output "vpc_endpoints" {
  description = "VPC endpoints created for secure AWS service access"
  value = {
    s3               = aws_vpc_endpoint.s3.id
    secrets_manager  = aws_vpc_endpoint.secrets_manager.id
    kms             = aws_vpc_endpoint.kms.id
  }
}

# Network ACL
output "security_nacl_id" {
  description = "ID of the security Network ACL"
  value       = aws_network_acl.security_nacl.id
}

# CloudWatch Dashboards
output "cloudwatch_dashboard_urls" {
  description = "URLs for CloudWatch dashboards"
  value = {
    security_hub     = var.enable_security_hub ? "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#dashboards:name=${aws_cloudwatch_dashboard.security_hub[0].dashboard_name}" : null
    backup_testing   = var.enable_backup_testing ? "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#dashboards:name=${aws_cloudwatch_dashboard.backup_testing[0].dashboard_name}" : null
  }
}

# CloudWatch Alarms
output "cloudwatch_alarm_names" {
  description = "Names of critical CloudWatch alarms created"
  value = {
    critical_security_findings = var.enable_security_hub ? aws_cloudwatch_metric_alarm.critical_findings[0].alarm_name : null
    backup_testing_failures   = var.enable_backup_testing ? aws_cloudwatch_metric_alarm.backup_testing_failures[0].alarm_name : null
    backup_testing_duration   = var.enable_backup_testing ? aws_cloudwatch_metric_alarm.backup_testing_duration[0].alarm_name : null
  }
}

# Compliance Information
output "compliance_standards_enabled" {
  description = "List of compliance standards enabled in Security Hub"
  value = var.enable_security_hub ? [
    var.enable_cis_standard ? "CIS AWS Foundations Benchmark v1.4.0" : null,
    var.enable_aws_foundational_standard ? "AWS Foundational Security Best Practices v1.0.0" : null,
    var.enable_nist_standard ? "NIST Cybersecurity Framework v1.0.0" : null,
    var.enable_pci_dss_standard ? "PCI DSS v3.2.1" : null
  ] : []
}

# Security Configuration Summary
output "security_configuration_summary" {
  description = "Summary of security configurations enabled"
  value = {
    guarduty_enabled              = var.enable_guardduty
    security_hub_enabled          = var.enable_security_hub
    backup_testing_enabled        = var.enable_backup_testing
    vpc_flow_logs_enabled        = var.enable_flow_logs
    config_enabled               = var.enable_config
    inspector_enabled            = var.enable_inspector
    malware_protection_enabled   = var.guardduty_enable_malware_protection
    kubernetes_protection_enabled = var.guardduty_enable_kubernetes_protection
    ssh_access_allowed           = var.allow_ssh_access
    encryption_enabled           = true
    vpc_endpoints_created        = true
    network_acls_configured      = true
  }
}

# Resource Tags Applied
output "common_tags_applied" {
  description = "Common tags applied to all resources"
  value       = local.common_tags
}

# Module Metadata
output "module_version" {
  description = "Version of the DR Security module"
  value       = "1.0.0"
}

output "module_last_updated" {
  description = "Last update timestamp of the module"
  value       = local.common_tags.LastModified
}

# Backup Testing Configuration
output "backup_testing_configuration" {
  description = "Configuration details for backup testing"
  value = var.enable_backup_testing ? {
    schedule_expression   = var.backup_testing_schedule
    retention_days       = var.backup_test_retention_days
    lambda_timeout       = 900
    lambda_runtime       = "python3.9"
    reports_bucket       = aws_s3_bucket.backup_testing_reports[0].bucket
    test_instance_class  = "db.t3.small"
  } : null
}

# EventBridge Rules
output "eventbridge_rules" {
  description = "EventBridge rules created for security monitoring"
  value = {
    guardduty_findings_primary    = var.enable_guardduty ? aws_cloudwatch_event_rule.guardduty_findings[0].name : null
    guardduty_findings_secondary  = var.enable_guardduty ? aws_cloudwatch_event_rule.guardduty_findings_secondary[0].name : null
    security_hub_findings_primary = var.enable_security_hub ? aws_cloudwatch_event_rule.security_hub_findings[0].name : null
    security_hub_findings_secondary = var.enable_security_hub ? aws_cloudwatch_event_rule.security_hub_findings_secondary[0].name : null
    backup_testing_schedule      = var.enable_backup_testing ? aws_cloudwatch_event_rule.backup_testing_schedule[0].name : null
  }
}

# S3 Bucket Names
output "s3_bucket_names" {
  description = "S3 bucket names created by the module"
  value = {
    backup_testing_reports        = var.enable_backup_testing ? aws_s3_bucket.backup_testing_reports[0].bucket : null
    threat_intel_primary         = var.enable_guardduty ? aws_s3_bucket.threat_intel[0].bucket : null
    threat_intel_secondary       = var.enable_guardduty ? aws_s3_bucket.threat_intel_secondary[0].bucket : null
  }
}

# IAM Roles Created
output "iam_roles" {
  description = "IAM roles created by the module"
  value = {
    backup_testing_lambda = var.enable_backup_testing ? aws_iam_role.backup_testing_lambda[0].arn : null
    vpc_flow_logs         = var.enable_flow_logs ? aws_iam_role.flow_log[0].arn : null
  }
}