# GuardDuty Configuration for Security Monitoring

# GuardDuty Detector - Primary Region
resource "aws_guardduty_detector" "primary" {
  provider = aws.primary
  enable   = true

  datasources {
    s3_logs {
      enable = true
    }
    kubernetes {
      audit_logs {
        enable = false  # No EKS clusters in this architecture
      }
    }
    malware_protection {
      scan_ec2_instance_with_findings {
        ebs_volumes {
          enable = true
        }
      }
    }
  }

  finding_publishing_frequency = "FIFTEEN_MINUTES"

  tags = {
    Name        = "${var.project_name}-guardduty-primary"
    Environment = var.environment
  }
}

# GuardDuty Detector - Secondary Region
resource "aws_guardduty_detector" "secondary" {
  provider = aws.secondary
  enable   = true

  datasources {
    s3_logs {
      enable = true
    }
    kubernetes {
      audit_logs {
        enable = false  # No EKS clusters in this architecture
      }
    }
    malware_protection {
      scan_ec2_instance_with_findings {
        ebs_volumes {
          enable = true
        }
      }
    }
  }

  finding_publishing_frequency = "FIFTEEN_MINUTES"

  tags = {
    Name        = "${var.project_name}-guardduty-secondary"
    Environment = var.environment
  }
}

# GuardDuty CloudWatch Event Rule for High/Critical Findings - Primary
resource "aws_cloudwatch_event_rule" "guardduty_findings_primary" {
  provider    = aws.primary
  name        = "${var.project_name}-guardduty-findings-primary"
  description = "Capture GuardDuty findings"

  event_pattern = jsonencode({
    source      = ["aws.guardduty"]
    detail-type = ["GuardDuty Finding"]
    detail = {
      severity = [7.0, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 8.0, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 9.0, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 10.0]
    }
  })

  tags = {
    Name = "${var.project_name}-guardduty-findings-primary"
  }
}

# GuardDuty CloudWatch Event Target - Primary
resource "aws_cloudwatch_event_target" "guardduty_sns_primary" {
  provider  = aws.primary
  rule      = aws_cloudwatch_event_rule.guardduty_findings_primary.name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts_primary.arn

  input_transformer {
    input_paths = {
      severity    = "$.detail.severity"
      type        = "$.detail.type"
      region      = "$.detail.region"
      description = "$.detail.description"
      title       = "$.detail.title"
    }

    input_template = <<EOF
{
  "alert_type": "GuardDuty Finding",
  "severity": "<severity>",
  "finding_type": "<type>",
  "region": "<region>",
  "title": "<title>",
  "description": "<description>",
  "timestamp": "$.detail.updatedAt"
}
EOF
  }
}

# GuardDuty CloudWatch Event Rule for High/Critical Findings - Secondary
resource "aws_cloudwatch_event_rule" "guardduty_findings_secondary" {
  provider    = aws.secondary
  name        = "${var.project_name}-guardduty-findings-secondary"
  description = "Capture GuardDuty findings"

  event_pattern = jsonencode({
    source      = ["aws.guardduty"]
    detail-type = ["GuardDuty Finding"]
    detail = {
      severity = [7.0, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 8.0, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 9.0, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 10.0]
    }
  })

  tags = {
    Name = "${var.project_name}-guardduty-findings-secondary"
  }
}

# GuardDuty CloudWatch Event Target - Secondary
resource "aws_cloudwatch_event_target" "guardduty_sns_secondary" {
  provider  = aws.secondary
  rule      = aws_cloudwatch_event_rule.guardduty_findings_secondary.name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts_secondary.arn

  input_transformer {
    input_paths = {
      severity    = "$.detail.severity"
      type        = "$.detail.type"
      region      = "$.detail.region"
      description = "$.detail.description"
      title       = "$.detail.title"
    }

    input_template = <<EOF
{
  "alert_type": "GuardDuty Finding",
  "severity": "<severity>",
  "finding_type": "<type>",
  "region": "<region>",
  "title": "<title>",
  "description": "<description>",
  "timestamp": "$.detail.updatedAt"
}
EOF
  }
}

# GuardDuty S3 Bucket for Threat Intelligence Feeds (Optional)
resource "aws_s3_bucket" "guardduty_threat_intel_primary" {
  provider = aws.primary
  bucket   = "${var.project_name}-guardduty-threat-intel-${random_id.bucket_suffix.hex}-primary"

  tags = {
    Name        = "${var.project_name}-guardduty-threat-intel-primary"
    Environment = var.environment
    Purpose     = "GuardDuty Threat Intelligence"
  }
}

# GuardDuty S3 Bucket Encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "guardduty_threat_intel_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.guardduty_threat_intel_primary.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# GuardDuty S3 Bucket Public Access Block
resource "aws_s3_bucket_public_access_block" "guardduty_threat_intel_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.guardduty_threat_intel_primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# GuardDuty S3 Bucket Versioning
resource "aws_s3_bucket_versioning" "guardduty_threat_intel_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.guardduty_threat_intel_primary.id

  versioning_configuration {
    status = "Enabled"
  }
}

# GuardDuty Threat Intel Set - Primary
resource "aws_guardduty_threatintelset" "primary" {
  provider    = aws.primary
  activate    = true
  detector_id = aws_guardduty_detector.primary.id
  format      = "TXT"
  location    = "https://${aws_s3_bucket.guardduty_threat_intel_primary.bucket}.s3.amazonaws.com/threat-intel.txt"
  name        = "${var.project_name}-threat-intel-primary"

  depends_on = [aws_s3_bucket_object.threat_intel_primary]

  tags = {
    Name = "${var.project_name}-threat-intel-primary"
  }
}

# Placeholder threat intelligence file
resource "aws_s3_bucket_object" "threat_intel_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.guardduty_threat_intel_primary.id
  key      = "threat-intel.txt"
  content  = "# Threat Intelligence Feed\n# Add malicious IP addresses, one per line\n# This is a placeholder file\n"

  server_side_encryption = "aws:kms"
  kms_key_id            = aws_kms_key.s3_primary.arn

  tags = {
    Name        = "${var.project_name}-threat-intel-file-primary"
    Environment = var.environment
  }
}

# CloudWatch Dashboard for GuardDuty
resource "aws_cloudwatch_dashboard" "guardduty_primary" {
  provider       = aws.primary
  dashboard_name = "${var.project_name}-guardduty-dashboard-primary"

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
            ["AWS/GuardDuty", "FindingCount", "DetectorId", aws_guardduty_detector.primary.id]
          ]
          period = 300
          stat   = "Sum"
          region = var.primary_region
          title  = "GuardDuty Findings Count"
          yAxis = {
            left = {
              min = 0
            }
          }
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 6
        width  = 24
        height = 6

        properties = {
          query   = "SOURCE '/aws/events/rule/${var.project_name}-guardduty-findings-primary' | fields @timestamp, detail.type, detail.severity, detail.title | filter detail.severity >= 7.0 | sort @timestamp desc | limit 100"
          region  = var.primary_region
          title   = "Recent High Severity GuardDuty Findings"
        }
      }
    ]
  })
}