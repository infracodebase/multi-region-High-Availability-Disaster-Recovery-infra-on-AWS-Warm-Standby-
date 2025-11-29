# AWS Security Hub Configuration for Centralized Security Findings

# Security Hub Account - Primary Region
resource "aws_securityhub_account" "primary" {
  provider                 = aws.primary
  enable_default_standards = true

  control_finding_generator = "SECURITY_CONTROL"
}

# Security Hub Account - Secondary Region
resource "aws_securityhub_account" "secondary" {
  provider                 = aws.secondary
  enable_default_standards = true

  control_finding_generator = "SECURITY_CONTROL"
}

# Security Hub Standards Subscriptions - Primary Region

# AWS Foundational Security Standard
resource "aws_securityhub_standards_subscription" "aws_foundational_primary" {
  provider      = aws.primary
  standards_arn = "arn:aws:securityhub:${var.primary_region}::standard/aws-foundational-security"

  depends_on = [aws_securityhub_account.primary]
}

# CIS AWS Foundations Benchmark
resource "aws_securityhub_standards_subscription" "cis_primary" {
  provider      = aws.primary
  standards_arn = "arn:aws:securityhub:${var.primary_region}::standard/cis-aws-foundations-benchmark/v/1.2.0"

  depends_on = [aws_securityhub_account.primary]
}

# PCI DSS
resource "aws_securityhub_standards_subscription" "pci_dss_primary" {
  provider      = aws.primary
  standards_arn = "arn:aws:securityhub:${var.primary_region}::standard/pci-dss/v/3.2.1"

  depends_on = [aws_securityhub_account.primary]
}

# NIST SP 800-53 Rev. 5
resource "aws_securityhub_standards_subscription" "nist_primary" {
  provider      = aws.primary
  standards_arn = "arn:aws:securityhub:${var.primary_region}::standard/nist-800-53/v/5.0.0"

  depends_on = [aws_securityhub_account.primary]
}

# Security Hub Standards Subscriptions - Secondary Region

# AWS Foundational Security Standard
resource "aws_securityhub_standards_subscription" "aws_foundational_secondary" {
  provider      = aws.secondary
  standards_arn = "arn:aws:securityhub:${var.secondary_region}::standard/aws-foundational-security"

  depends_on = [aws_securityhub_account.secondary]
}

# CIS AWS Foundations Benchmark
resource "aws_securityhub_standards_subscription" "cis_secondary" {
  provider      = aws.secondary
  standards_arn = "arn:aws:securityhub:${var.secondary_region}::standard/cis-aws-foundations-benchmark/v/1.2.0"

  depends_on = [aws_securityhub_account.secondary]
}

# PCI DSS
resource "aws_securityhub_standards_subscription" "pci_dss_secondary" {
  provider      = aws.secondary
  standards_arn = "arn:aws:securityhub:${var.secondary_region}::standard/pci-dss/v/3.2.1"

  depends_on = [aws_securityhub_account.secondary]
}

# NIST SP 800-53 Rev. 5
resource "aws_securityhub_standards_subscription" "nist_secondary" {
  provider      = aws.secondary
  standards_arn = "arn:aws:securityhub:${var.secondary_region}::standard/nist-800-53/v/5.0.0"

  depends_on = [aws_securityhub_account.secondary]
}

# Security Hub Product Subscriptions (Third-party integrations)

# GuardDuty Integration - Primary
resource "aws_securityhub_product_subscription" "guardduty_primary" {
  provider    = aws.primary
  product_arn = "arn:aws:securityhub:${var.primary_region}::product/aws/guardduty"

  depends_on = [aws_securityhub_account.primary, aws_guardduty_detector.primary]
}

# GuardDuty Integration - Secondary
resource "aws_securityhub_product_subscription" "guardduty_secondary" {
  provider    = aws.secondary
  product_arn = "arn:aws:securityhub:${var.secondary_region}::product/aws/guardduty"

  depends_on = [aws_securityhub_account.secondary, aws_guardduty_detector.secondary]
}

# Config Integration - Primary
resource "aws_securityhub_product_subscription" "config_primary" {
  provider    = aws.primary
  product_arn = "arn:aws:securityhub:${var.primary_region}::product/aws/config"

  depends_on = [aws_securityhub_account.primary]
}

# Config Integration - Secondary
resource "aws_securityhub_product_subscription" "config_secondary" {
  provider    = aws.secondary
  product_arn = "arn:aws:securityhub:${var.secondary_region}::product/aws/config"

  depends_on = [aws_securityhub_account.secondary]
}

# CloudWatch Event Rules for Security Hub Findings

# High/Critical Security Hub Findings - Primary
resource "aws_cloudwatch_event_rule" "security_hub_findings_primary" {
  provider    = aws.primary
  name        = "${var.project_name}-security-hub-findings-primary"
  description = "Capture high/critical Security Hub findings"

  event_pattern = jsonencode({
    source      = ["aws.securityhub"]
    detail-type = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Severity = {
          Label = ["HIGH", "CRITICAL"]
        }
        Compliance = {
          Status = ["FAILED"]
        }
      }
    }
  })

  tags = {
    Name = "${var.project_name}-security-hub-findings-primary"
  }
}

# Security Hub CloudWatch Event Target - Primary
resource "aws_cloudwatch_event_target" "security_hub_sns_primary" {
  provider  = aws.primary
  rule      = aws_cloudwatch_event_rule.security_hub_findings_primary.name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts_primary.arn

  input_transformer {
    input_paths = {
      severity     = "$.detail.findings[0].Severity.Label"
      title        = "$.detail.findings[0].Title"
      description  = "$.detail.findings[0].Description"
      compliance   = "$.detail.findings[0].Compliance.Status"
      resource_id  = "$.detail.findings[0].Resources[0].Id"
      generator_id = "$.detail.findings[0].GeneratorId"
    }

    input_template = <<EOF
{
  "alert_type": "Security Hub Finding",
  "severity": "<severity>",
  "title": "<title>",
  "description": "<description>",
  "compliance_status": "<compliance>",
  "resource_id": "<resource_id>",
  "generator": "<generator_id>",
  "timestamp": "$.detail.findings[0].UpdatedAt"
}
EOF
  }
}

# High/Critical Security Hub Findings - Secondary
resource "aws_cloudwatch_event_rule" "security_hub_findings_secondary" {
  provider    = aws.secondary
  name        = "${var.project_name}-security-hub-findings-secondary"
  description = "Capture high/critical Security Hub findings"

  event_pattern = jsonencode({
    source      = ["aws.securityhub"]
    detail-type = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Severity = {
          Label = ["HIGH", "CRITICAL"]
        }
        Compliance = {
          Status = ["FAILED"]
        }
      }
    }
  })

  tags = {
    Name = "${var.project_name}-security-hub-findings-secondary"
  }
}

# Security Hub CloudWatch Event Target - Secondary
resource "aws_cloudwatch_event_target" "security_hub_sns_secondary" {
  provider  = aws.secondary
  rule      = aws_cloudwatch_event_rule.security_hub_findings_secondary.name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts_secondary.arn

  input_transformer {
    input_paths = {
      severity     = "$.detail.findings[0].Severity.Label"
      title        = "$.detail.findings[0].Title"
      description  = "$.detail.findings[0].Description"
      compliance   = "$.detail.findings[0].Compliance.Status"
      resource_id  = "$.detail.findings[0].Resources[0].Id"
      generator_id = "$.detail.findings[0].GeneratorId"
    }

    input_template = <<EOF
{
  "alert_type": "Security Hub Finding",
  "severity": "<severity>",
  "title": "<title>",
  "description": "<description>",
  "compliance_status": "<compliance>",
  "resource_id": "<resource_id>",
  "generator": "<generator_id>",
  "timestamp": "$.detail.findings[0].UpdatedAt"
}
EOF
  }
}

# Custom Security Hub Insight for High Priority Issues
resource "aws_securityhub_insight" "high_priority_primary" {
  provider = aws.primary
  filters {
    severity_label {
      comparison = "EQUALS"
      value      = "HIGH"
    }
    compliance_status {
      comparison = "EQUALS"
      value      = "FAILED"
    }
    workflow_status {
      comparison = "EQUALS"
      value      = "NEW"
    }
  }

  group_by_attribute = "ResourceId"

  name = "${var.project_name}-high-priority-findings-primary"

  depends_on = [aws_securityhub_account.primary]
}

# Custom Security Hub Insight for Critical Issues
resource "aws_securityhub_insight" "critical_priority_primary" {
  provider = aws.primary
  filters {
    severity_label {
      comparison = "EQUALS"
      value      = "CRITICAL"
    }
    compliance_status {
      comparison = "EQUALS"
      value      = "FAILED"
    }
    workflow_status {
      comparison = "EQUALS"
      value      = "NEW"
    }
  }

  group_by_attribute = "GeneratorId"

  name = "${var.project_name}-critical-findings-primary"

  depends_on = [aws_securityhub_account.primary]
}

# Security Hub Configuration Rule - Require HTTPS for ALBs
resource "aws_securityhub_configuration_policy" "alb_https_policy_primary" {
  provider = aws.primary
  name     = "${var.project_name}-alb-https-policy"

  configuration_policy {
    service_enabled = true
    enabled_standard_identifiers = [
      "arn:aws:securityhub:${var.primary_region}::standard/aws-foundational-security",
      "arn:aws:securityhub:${var.primary_region}::standard/cis-aws-foundations-benchmark/v/1.2.0"
    ]

    security_controls_configuration {
      enabled_security_control_identifiers = [
        "ALB.1",  # ALB should be configured with defensive or strictest desync mitigation mode
        "ALB.2",  # ALB should have request smuggling protection
        "ELB.3",  # Classic Load Balancer listeners should be configured with HTTPS or TLS termination
        "ELB.5",  # ALB logging should be enabled
        "ELB.6",  # ALB access logging should be enabled
      ]
    }
  }

  depends_on = [aws_securityhub_account.primary]
}

# CloudWatch Dashboard for Security Hub
resource "aws_cloudwatch_dashboard" "security_hub_primary" {
  provider       = aws.primary
  dashboard_name = "${var.project_name}-security-hub-primary"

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
            ["AWS/SecurityHub", "Findings", "ComplianceStatus", "FAILED"],
            [".", ".", ".", "PASSED"],
            [".", ".", ".", "WARNING"]
          ]
          period = 300
          stat   = "Sum"
          region = var.primary_region
          title  = "Security Hub Compliance Status"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/SecurityHub", "Findings", "SeverityLabel", "CRITICAL"],
            [".", ".", ".", "HIGH"],
            [".", ".", ".", "MEDIUM"],
            [".", ".", ".", "LOW"]
          ]
          period = 300
          stat   = "Sum"
          region = var.primary_region
          title  = "Security Hub Findings by Severity"
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 6
        width  = 24
        height = 6

        properties = {
          query   = "SOURCE '/aws/events/rule/${var.project_name}-security-hub-findings-primary' | fields @timestamp, detail.findings.0.Title, detail.findings.0.Severity.Label, detail.findings.0.Compliance.Status | sort @timestamp desc | limit 50"
          region  = var.primary_region
          title   = "Recent Security Hub Findings"
        }
      }
    ]
  })
}