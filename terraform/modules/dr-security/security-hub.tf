# Security Hub Configuration for Centralized Security Management

# Security Hub Account - Primary Region
resource "aws_securityhub_account" "primary" {
  count = var.enable_security_hub ? 1 : 0

  enable_default_standards = false

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-hub-primary"
  })
}

# Security Hub Account - Secondary Region
resource "aws_securityhub_account" "secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub ? 1 : 0

  enable_default_standards = false

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-hub-secondary"
  })
}

# CIS AWS Foundations Benchmark Standard - Primary Region
resource "aws_securityhub_standards_subscription" "cis_primary" {
  count = var.enable_security_hub && var.enable_cis_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.current.name}::standard/cis-aws-foundations-benchmark/v/1.4.0"
  depends_on    = [aws_securityhub_account.primary]
}

# CIS AWS Foundations Benchmark Standard - Secondary Region
resource "aws_securityhub_standards_subscription" "cis_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub && var.enable_cis_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.secondary.name}::standard/cis-aws-foundations-benchmark/v/1.4.0"
  depends_on    = [aws_securityhub_account.secondary]
}

# AWS Foundational Security Best Practices Standard - Primary Region
resource "aws_securityhub_standards_subscription" "aws_foundational_primary" {
  count = var.enable_security_hub && var.enable_aws_foundational_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.current.name}::standard/aws-foundational-security-best-practices/v/1.0.0"
  depends_on    = [aws_securityhub_account.primary]
}

# AWS Foundational Security Best Practices Standard - Secondary Region
resource "aws_securityhub_standards_subscription" "aws_foundational_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub && var.enable_aws_foundational_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.secondary.name}::standard/aws-foundational-security-best-practices/v/1.0.0"
  depends_on    = [aws_securityhub_account.secondary]
}

# NIST Cybersecurity Framework Standard - Primary Region (if available)
resource "aws_securityhub_standards_subscription" "nist_primary" {
  count = var.enable_security_hub && var.enable_nist_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.current.name}::standard/nist-csf/v/1.0.0"
  depends_on    = [aws_securityhub_account.primary]
}

# NIST Cybersecurity Framework Standard - Secondary Region (if available)
resource "aws_securityhub_standards_subscription" "nist_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub && var.enable_nist_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.secondary.name}::standard/nist-csf/v/1.0.0"
  depends_on    = [aws_securityhub_account.secondary]
}

# PCI DSS Standard - Primary Region (if enabled)
resource "aws_securityhub_standards_subscription" "pci_dss_primary" {
  count = var.enable_security_hub && var.enable_pci_dss_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.current.name}::standard/pci-dss/v/3.2.1"
  depends_on    = [aws_securityhub_account.primary]
}

# PCI DSS Standard - Secondary Region (if enabled)
resource "aws_securityhub_standards_subscription" "pci_dss_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub && var.enable_pci_dss_standard ? 1 : 0

  standards_arn = "arn:aws:securityhub:${data.aws_region.secondary.name}::standard/pci-dss/v/3.2.1"
  depends_on    = [aws_securityhub_account.secondary]
}

# GuardDuty Product Integration - Primary Region
resource "aws_securityhub_product_subscription" "guardduty_primary" {
  count = var.enable_security_hub && var.enable_guardduty ? 1 : 0

  product_arn = "arn:aws:securityhub:${data.aws_region.current.name}::product/aws/guardduty"
  depends_on  = [aws_securityhub_account.primary]
}

# GuardDuty Product Integration - Secondary Region
resource "aws_securityhub_product_subscription" "guardduty_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub && var.enable_guardduty ? 1 : 0

  product_arn = "arn:aws:securityhub:${data.aws_region.secondary.name}::product/aws/guardduty"
  depends_on  = [aws_securityhub_account.secondary]
}

# AWS Config Product Integration - Primary Region
resource "aws_securityhub_product_subscription" "config_primary" {
  count = var.enable_security_hub && var.enable_config ? 1 : 0

  product_arn = "arn:aws:securityhub:${data.aws_region.current.name}::product/aws/config"
  depends_on  = [aws_securityhub_account.primary]
}

# AWS Config Product Integration - Secondary Region
resource "aws_securityhub_product_subscription" "config_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub && var.enable_config ? 1 : 0

  product_arn = "arn:aws:securityhub:${data.aws_region.secondary.name}::product/aws/config"
  depends_on  = [aws_securityhub_account.secondary]
}

# Inspector Product Integration - Primary Region (if enabled)
resource "aws_securityhub_product_subscription" "inspector_primary" {
  count = var.enable_security_hub && var.enable_inspector ? 1 : 0

  product_arn = "arn:aws:securityhub:${data.aws_region.current.name}::product/aws/inspector"
  depends_on  = [aws_securityhub_account.primary]
}

# Inspector Product Integration - Secondary Region (if enabled)
resource "aws_securityhub_product_subscription" "inspector_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub && var.enable_inspector ? 1 : 0

  product_arn = "arn:aws:securityhub:${data.aws_region.secondary.name}::product/aws/inspector"
  depends_on  = [aws_securityhub_account.secondary]
}

# Custom Security Insight for High Priority Findings - Primary Region
resource "aws_securityhub_insight" "high_priority_findings" {
  count = var.enable_security_hub ? 1 : 0

  filters {
    severity_label {
      comparison = "EQUALS"
      value      = "HIGH"
    }
    record_state {
      comparison = "EQUALS"
      value      = "ACTIVE"
    }
    workflow_state {
      comparison = "EQUALS"
      value      = "NEW"
    }
  }

  group_by_attribute = "ProductName"
  name               = "${local.name_prefix}-high-priority-findings"

  depends_on = [aws_securityhub_account.primary]
}

# Custom Security Insight for High Priority Findings - Secondary Region
resource "aws_securityhub_insight" "high_priority_findings_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub ? 1 : 0

  filters {
    severity_label {
      comparison = "EQUALS"
      value      = "HIGH"
    }
    record_state {
      comparison = "EQUALS"
      value      = "ACTIVE"
    }
    workflow_state {
      comparison = "EQUALS"
      value      = "NEW"
    }
  }

  group_by_attribute = "ProductName"
  name               = "${local.name_prefix}-high-priority-findings-secondary"

  depends_on = [aws_securityhub_account.secondary]
}

# Custom Security Insight for DR Resources - Primary Region
resource "aws_securityhub_insight" "dr_resources" {
  count = var.enable_security_hub ? 1 : 0

  filters {
    resource_tags {
      comparison = "EQUALS"
      key        = "Purpose"
      value      = "disaster-recovery"
    }
    record_state {
      comparison = "EQUALS"
      value      = "ACTIVE"
    }
  }

  group_by_attribute = "ResourceType"
  name               = "${local.name_prefix}-dr-resources-findings"

  depends_on = [aws_securityhub_account.primary]
}

# Custom Security Insight for DR Resources - Secondary Region
resource "aws_securityhub_insight" "dr_resources_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub ? 1 : 0

  filters {
    resource_tags {
      comparison = "EQUALS"
      key        = "Purpose"
      value      = "disaster-recovery"
    }
    record_state {
      comparison = "EQUALS"
      value      = "ACTIVE"
    }
  }

  group_by_attribute = "ResourceType"
  name               = "${local.name_prefix}-dr-resources-findings-secondary"

  depends_on = [aws_securityhub_account.secondary]
}

# EventBridge Rule for Security Hub Findings - Primary Region
resource "aws_cloudwatch_event_rule" "security_hub_findings" {
  count = var.enable_security_hub ? 1 : 0

  name        = "${local.name_prefix}-security-hub-findings"
  description = "Capture critical and high severity Security Hub findings"

  event_pattern = jsonencode({
    source      = ["aws.securityhub"]
    detail-type = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Severity = {
          Label = ["CRITICAL", "HIGH"]
        }
        RecordState = ["ACTIVE"]
        WorkflowState = ["NEW"]
      }
    }
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-hub-findings"
  })
}

# EventBridge Rule for Security Hub Findings - Secondary Region
resource "aws_cloudwatch_event_rule" "security_hub_findings_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub ? 1 : 0

  name        = "${local.name_prefix}-security-hub-findings-secondary"
  description = "Capture critical and high severity Security Hub findings"

  event_pattern = jsonencode({
    source      = ["aws.securityhub"]
    detail-type = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Severity = {
          Label = ["CRITICAL", "HIGH"]
        }
        RecordState = ["ACTIVE"]
        WorkflowState = ["NEW"]
      }
    }
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-hub-findings-secondary"
  })
}

# EventBridge Target for Security Hub SNS - Primary Region
resource "aws_cloudwatch_event_target" "security_hub_sns" {
  count = var.enable_security_hub ? 1 : 0

  rule      = aws_cloudwatch_event_rule.security_hub_findings[0].name
  target_id = "SecurityHubToSNS"
  arn       = aws_sns_topic.security_alerts.arn

  input_transformer {
    input_paths = {
      severity    = "$.detail.findings[0].Severity.Label"
      title       = "$.detail.findings[0].Title"
      description = "$.detail.findings[0].Description"
      resource    = "$.detail.findings[0].Resources[0].Id"
      type        = "$.detail.findings[0].Types[0]"
      compliance  = "$.detail.findings[0].Compliance.Status"
    }
    input_template = jsonencode({
      alert_type = "Security Hub Finding"
      severity   = "<severity>"
      title      = "<title>"
      description = "<description>"
      resource   = "<resource>"
      finding_type = "<type>"
      compliance_status = "<compliance>"
      region     = data.aws_region.current.name
      timestamp  = timestamp()
    })
  }
}

# EventBridge Target for Security Hub SNS - Secondary Region
resource "aws_cloudwatch_event_target" "security_hub_sns_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub ? 1 : 0

  rule      = aws_cloudwatch_event_rule.security_hub_findings_secondary[0].name
  target_id = "SecurityHubToSNS"
  arn       = aws_sns_topic.security_alerts_secondary.arn

  input_transformer {
    input_paths = {
      severity    = "$.detail.findings[0].Severity.Label"
      title       = "$.detail.findings[0].Title"
      description = "$.detail.findings[0].Description"
      resource    = "$.detail.findings[0].Resources[0].Id"
      type        = "$.detail.findings[0].Types[0]"
      compliance  = "$.detail.findings[0].Compliance.Status"
    }
    input_template = jsonencode({
      alert_type = "Security Hub Finding"
      severity   = "<severity>"
      title      = "<title>"
      description = "<description>"
      resource   = "<resource>"
      finding_type = "<type>"
      compliance_status = "<compliance>"
      region     = data.aws_region.secondary.name
      timestamp  = timestamp()
    })
  }
}

# CloudWatch Dashboard for Security Hub Metrics - Primary Region
resource "aws_cloudwatch_dashboard" "security_hub" {
  count = var.enable_security_hub ? 1 : 0

  dashboard_name = "${local.name_prefix}-security-hub-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/SecurityHub", "Findings", "CompanyName", "AWS", "ProductName", "Security Hub"]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Security Hub Findings"
          period  = 300
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/SecurityHub", "ComplianceScore", "CompanyName", "AWS", "ProductName", "Security Hub"]
          ]
          view   = "timeSeries"
          region = data.aws_region.current.name
          title  = "Compliance Score"
          period = 300
        }
      }
    ]
  })
}

# CloudWatch Alarms for Security Hub Findings - Primary Region
resource "aws_cloudwatch_metric_alarm" "critical_findings" {
  count = var.enable_security_hub ? 1 : 0

  alarm_name          = "${local.name_prefix}-critical-security-findings"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = var.alarm_evaluation_periods
  metric_name         = "Findings"
  namespace           = "AWS/SecurityHub"
  period              = "300"
  statistic           = "Sum"
  threshold           = "0"
  alarm_description   = "This metric monitors critical security findings"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  dimensions = {
    CompanyName  = "AWS"
    ProductName  = "Security Hub"
    SeverityLabel = "CRITICAL"
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-critical-findings-alarm"
  })
}

# CloudWatch Alarms for Security Hub Findings - Secondary Region
resource "aws_cloudwatch_metric_alarm" "critical_findings_secondary" {
  provider = aws.secondary
  count    = var.enable_security_hub ? 1 : 0

  alarm_name          = "${local.name_prefix}-critical-security-findings-secondary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = var.alarm_evaluation_periods
  metric_name         = "Findings"
  namespace           = "AWS/SecurityHub"
  period              = "300"
  statistic           = "Sum"
  threshold           = "0"
  alarm_description   = "This metric monitors critical security findings in secondary region"
  alarm_actions       = [aws_sns_topic.security_alerts_secondary.arn]

  dimensions = {
    CompanyName  = "AWS"
    ProductName  = "Security Hub"
    SeverityLabel = "CRITICAL"
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-critical-findings-alarm-secondary"
  })
}