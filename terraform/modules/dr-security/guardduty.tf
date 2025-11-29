# GuardDuty Configuration for Threat Detection

# GuardDuty Detector in Primary Region
resource "aws_guardduty_detector" "primary" {
  count = var.enable_guardduty ? 1 : 0

  enable                       = true
  finding_publishing_frequency = var.guardduty_finding_publishing_frequency

  datasources {
    s3_logs {
      enable = true
    }
    kubernetes {
      audit_logs {
        enable = var.guardduty_enable_kubernetes_protection
      }
    }
    malware_protection {
      scan_ec2_instance_with_findings {
        ebs_volumes {
          enable = var.guardduty_enable_malware_protection
        }
      }
    }
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-guardduty-primary"
  })
}

# GuardDuty Detector in Secondary Region
resource "aws_guardduty_detector" "secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  enable                       = true
  finding_publishing_frequency = var.guardduty_finding_publishing_frequency

  datasources {
    s3_logs {
      enable = true
    }
    kubernetes {
      audit_logs {
        enable = var.guardduty_enable_kubernetes_protection
      }
    }
    malware_protection {
      scan_ec2_instance_with_findings {
        ebs_volumes {
          enable = var.guardduty_enable_malware_protection
        }
      }
    }
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-guardduty-secondary"
  })
}

# GuardDuty Threat Intel Set - Primary Region
resource "aws_guardduty_threatintelset" "primary" {
  count = var.enable_guardduty ? 1 : 0

  activate    = true
  detector_id = aws_guardduty_detector.primary[0].id
  format      = "TXT"
  location    = "https://s3.amazonaws.com/${aws_s3_bucket.threat_intel[0].bucket}/threat-intel/malicious-ips.txt"
  name        = "${local.name_prefix}-threat-intel-primary"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-threat-intel-primary"
  })

  depends_on = [aws_s3_object.threat_intel_file]
}

# GuardDuty Threat Intel Set - Secondary Region
resource "aws_guardduty_threatintelset" "secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  activate    = true
  detector_id = aws_guardduty_detector.secondary[0].id
  format      = "TXT"
  location    = "https://s3.amazonaws.com/${aws_s3_bucket.threat_intel_secondary[0].bucket}/threat-intel/malicious-ips.txt"
  name        = "${local.name_prefix}-threat-intel-secondary"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-threat-intel-secondary"
  })

  depends_on = [aws_s3_object.threat_intel_file_secondary]
}

# S3 Bucket for Threat Intelligence - Primary Region
resource "aws_s3_bucket" "threat_intel" {
  count = var.enable_guardduty ? 1 : 0

  bucket = "${local.name_prefix}-threat-intel-${random_id.bucket_suffix[0].hex}"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-threat-intel"
  })
}

# S3 Bucket for Threat Intelligence - Secondary Region
resource "aws_s3_bucket" "threat_intel_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  bucket = "${local.name_prefix}-threat-intel-secondary-${random_id.bucket_suffix_secondary[0].hex}"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-threat-intel-secondary"
  })
}

resource "random_id" "bucket_suffix" {
  count       = var.enable_guardduty ? 1 : 0
  byte_length = 4
}

resource "random_id" "bucket_suffix_secondary" {
  count       = var.enable_guardduty ? 1 : 0
  byte_length = 4
}

# S3 Bucket Encryption - Primary Region
resource "aws_s3_bucket_server_side_encryption_configuration" "threat_intel" {
  count = var.enable_guardduty ? 1 : 0

  bucket = aws_s3_bucket.threat_intel[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.security.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# S3 Bucket Encryption - Secondary Region
resource "aws_s3_bucket_server_side_encryption_configuration" "threat_intel_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  bucket = aws_s3_bucket.threat_intel_secondary[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.security_secondary.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Block Public Access - Primary Region
resource "aws_s3_bucket_public_access_block" "threat_intel" {
  count = var.enable_guardduty ? 1 : 0

  bucket = aws_s3_bucket.threat_intel[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Block Public Access - Secondary Region
resource "aws_s3_bucket_public_access_block" "threat_intel_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  bucket = aws_s3_bucket.threat_intel_secondary[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Sample Threat Intel File - Primary Region
resource "aws_s3_object" "threat_intel_file" {
  count = var.enable_guardduty ? 1 : 0

  bucket  = aws_s3_bucket.threat_intel[0].bucket
  key     = "threat-intel/malicious-ips.txt"
  content = "# Sample threat intelligence feed\n# Add known malicious IPs here\n"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-threat-intel-file"
  })
}

# Sample Threat Intel File - Secondary Region
resource "aws_s3_object" "threat_intel_file_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  bucket  = aws_s3_bucket.threat_intel_secondary[0].bucket
  key     = "threat-intel/malicious-ips.txt"
  content = "# Sample threat intelligence feed\n# Add known malicious IPs here\n"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-threat-intel-file-secondary"
  })
}

# CloudWatch Event Rules for GuardDuty Findings - Primary Region
resource "aws_cloudwatch_event_rule" "guardduty_findings" {
  count = var.enable_guardduty ? 1 : 0

  name        = "${local.name_prefix}-guardduty-findings"
  description = "Capture high and critical severity GuardDuty findings"

  event_pattern = jsonencode({
    source        = ["aws.guardduty"]
    detail-type   = ["GuardDuty Finding"]
    detail = {
      severity = [4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 5.0, 7.0, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 8.0, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 9.0, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 10.0]
    }
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-guardduty-findings"
  })
}

# CloudWatch Event Rules for GuardDuty Findings - Secondary Region
resource "aws_cloudwatch_event_rule" "guardduty_findings_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  name        = "${local.name_prefix}-guardduty-findings-secondary"
  description = "Capture high and critical severity GuardDuty findings"

  event_pattern = jsonencode({
    source        = ["aws.guardduty"]
    detail-type   = ["GuardDuty Finding"]
    detail = {
      severity = [4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 5.0, 7.0, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 8.0, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 9.0, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 10.0]
    }
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-guardduty-findings-secondary"
  })
}

# CloudWatch Event Target - Primary Region
resource "aws_cloudwatch_event_target" "sns" {
  count = var.enable_guardduty ? 1 : 0

  rule      = aws_cloudwatch_event_rule.guardduty_findings[0].name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts.arn

  input_transformer {
    input_paths = {
      severity    = "$.detail.severity"
      type        = "$.detail.type"
      title       = "$.detail.title"
      description = "$.detail.description"
      region      = "$.detail.region"
      account     = "$.detail.accountId"
    }
    input_template = jsonencode({
      alert_type = "GuardDuty Finding"
      severity   = "<severity>"
      finding_type = "<type>"
      title      = "<title>"
      description = "<description>"
      region     = "<region>"
      account    = "<account>"
      timestamp  = timestamp()
    })
  }
}

# CloudWatch Event Target - Secondary Region
resource "aws_cloudwatch_event_target" "sns_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  rule      = aws_cloudwatch_event_rule.guardduty_findings_secondary[0].name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts_secondary.arn

  input_transformer {
    input_paths = {
      severity    = "$.detail.severity"
      type        = "$.detail.type"
      title       = "$.detail.title"
      description = "$.detail.description"
      region      = "$.detail.region"
      account     = "$.detail.accountId"
    }
    input_template = jsonencode({
      alert_type = "GuardDuty Finding"
      severity   = "<severity>"
      finding_type = "<type>"
      title      = "<title>"
      description = "<description>"
      region     = "<region>"
      account    = "<account>"
      timestamp  = timestamp()
    })
  }
}

# SNS Topic Policy for CloudWatch Events - Primary Region
resource "aws_sns_topic_policy" "security_alerts" {
  count = var.enable_guardduty ? 1 : 0

  arn = aws_sns_topic.security_alerts.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.security_alerts.arn
      }
    ]
  })
}

# SNS Topic Policy for CloudWatch Events - Secondary Region
resource "aws_sns_topic_policy" "security_alerts_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  arn = aws_sns_topic.security_alerts_secondary.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.security_alerts_secondary.arn
      }
    ]
  })
}

# CloudWatch Log Group for GuardDuty Findings - Primary Region
resource "aws_cloudwatch_log_group" "guardduty_findings" {
  count = var.enable_guardduty ? 1 : 0

  name              = "/aws/guardduty/${local.name_prefix}-findings"
  retention_in_days = var.cloudwatch_log_retention_days
  kms_key_id        = aws_kms_key.security.arn

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-guardduty-findings"
  })
}

# CloudWatch Log Group for GuardDuty Findings - Secondary Region
resource "aws_cloudwatch_log_group" "guardduty_findings_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  name              = "/aws/guardduty/${local.name_prefix}-findings-secondary"
  retention_in_days = var.cloudwatch_log_retention_days
  kms_key_id        = aws_kms_key.security_secondary.arn

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-guardduty-findings-secondary"
  })
}

# CloudWatch Log Stream for GuardDuty Findings - Primary Region
resource "aws_cloudwatch_log_stream" "guardduty_findings" {
  count = var.enable_guardduty ? 1 : 0

  name           = "${local.name_prefix}-guardduty-stream"
  log_group_name = aws_cloudwatch_log_group.guardduty_findings[0].name
}

# CloudWatch Log Stream for GuardDuty Findings - Secondary Region
resource "aws_cloudwatch_log_stream" "guardduty_findings_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  name           = "${local.name_prefix}-guardduty-stream-secondary"
  log_group_name = aws_cloudwatch_log_group.guardduty_findings_secondary[0].name
}

# CloudWatch Event Target for Logs - Primary Region
resource "aws_cloudwatch_event_target" "guardduty_logs" {
  count = var.enable_guardduty ? 1 : 0

  rule      = aws_cloudwatch_event_rule.guardduty_findings[0].name
  target_id = "SendToCloudWatchLogs"
  arn       = aws_cloudwatch_log_group.guardduty_findings[0].arn
}

# CloudWatch Event Target for Logs - Secondary Region
resource "aws_cloudwatch_event_target" "guardduty_logs_secondary" {
  provider = aws.secondary
  count    = var.enable_guardduty ? 1 : 0

  rule      = aws_cloudwatch_event_rule.guardduty_findings_secondary[0].name
  target_id = "SendToCloudWatchLogs"
  arn       = aws_cloudwatch_log_group.guardduty_findings_secondary[0].arn
}