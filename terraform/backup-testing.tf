# Backup Testing Automation for DR Validation

# Lambda IAM Role for Backup Testing
resource "aws_iam_role" "backup_testing_lambda_role" {
  provider = aws.primary
  name     = "${var.project_name}-backup-testing-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-backup-testing-lambda-role"
  }
}

# Lambda execution policy for backup testing
resource "aws_iam_role_policy" "backup_testing_lambda_policy" {
  provider = aws.primary
  name     = "${var.project_name}-backup-testing-lambda-policy"
  role     = aws_iam_role.backup_testing_lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "rds:DescribeDBClusters",
          "rds:DescribeDBClusterSnapshots",
          "rds:RestoreDBClusterFromSnapshot",
          "rds:DeleteDBCluster",
          "rds:CreateDBInstance",
          "rds:DeleteDBInstance",
          "rds:DescribeDBInstances",
          "rds:ModifyDBCluster"
        ]
        Resource = [
          "arn:aws:rds:${var.primary_region}:${data.aws_caller_identity.current.account_id}:cluster:*",
          "arn:aws:rds:${var.primary_region}:${data.aws_caller_identity.current.account_id}:cluster-snapshot:*",
          "arn:aws:rds:${var.primary_region}:${data.aws_caller_identity.current.account_id}:db:*",
          "arn:aws:rds:${var.secondary_region}:${data.aws_caller_identity.current.account_id}:cluster:*",
          "arn:aws:rds:${var.secondary_region}:${data.aws_caller_identity.current.account_id}:cluster-snapshot:*",
          "arn:aws:rds:${var.secondary_region}:${data.aws_caller_identity.current.account_id}:db:*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeVpcs",
          "ec2:DescribeSubnets",
          "ec2:DescribeSecurityGroups"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "sns:Publish"
        ]
        Resource = [
          aws_sns_topic.infrastructure_alerts_primary.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = [
          aws_secretsmanager_secret.aurora_primary.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt"
        ]
        Resource = [
          aws_kms_key.aurora_primary.arn,
          aws_kms_key.secrets_primary.arn
        ]
      }
    ]
  })
}

# Attach basic execution role
resource "aws_iam_role_policy_attachment" "backup_testing_lambda_basic" {
  provider   = aws.primary
  role       = aws_iam_role.backup_testing_lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Lambda function for automated backup testing
resource "aws_lambda_function" "backup_testing" {
  provider      = aws.primary
  filename      = "./lambda/backup-testing.zip"
  function_name = "${var.project_name}-backup-testing"
  role          = aws_iam_role.backup_testing_lambda_role.arn
  handler       = "index.handler"
  runtime       = "python3.9"
  timeout       = 900 # 15 minutes

  environment {
    variables = {
      PROJECT_NAME          = var.project_name
      PRIMARY_REGION        = var.primary_region
      SECONDARY_REGION      = var.secondary_region
      PRIMARY_CLUSTER_ID    = aws_rds_cluster.primary.cluster_identifier
      SECONDARY_CLUSTER_ID  = aws_rds_cluster.secondary.cluster_identifier
      SNS_TOPIC_ARN         = aws_sns_topic.infrastructure_alerts_primary.arn
      DB_SUBNET_GROUP       = aws_db_subnet_group.primary.name
      SECURITY_GROUP_ID     = aws_security_group.primary_database_secure.id
      SECRET_ARN            = aws_secretsmanager_secret.aurora_primary.arn
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.backup_testing_lambda_basic,
    aws_cloudwatch_log_group.backup_testing_logs
  ]

  tags = {
    Name = "${var.project_name}-backup-testing"
  }
}

# CloudWatch Log Group for backup testing
resource "aws_cloudwatch_log_group" "backup_testing_logs" {
  provider          = aws.primary
  name              = "/aws/lambda/${var.project_name}-backup-testing"
  retention_in_days = 14

  kms_key_id = aws_kms_key.cloudwatch_primary.arn

  tags = {
    Name = "${var.project_name}-backup-testing-logs"
  }
}

# EventBridge rule to trigger backup testing weekly
resource "aws_cloudwatch_event_rule" "backup_testing_schedule" {
  provider            = aws.primary
  name                = "${var.project_name}-backup-testing-schedule"
  description         = "Weekly backup testing for DR validation"
  schedule_expression = "cron(0 6 ? * SUN *)" # Every Sunday at 6 AM UTC

  tags = {
    Name = "${var.project_name}-backup-testing-schedule"
  }
}

# EventBridge target for backup testing
resource "aws_cloudwatch_event_target" "backup_testing_target" {
  provider  = aws.primary
  rule      = aws_cloudwatch_event_rule.backup_testing_schedule.name
  target_id = "BackupTestingTarget"
  arn       = aws_lambda_function.backup_testing.arn
}

# Permission for EventBridge to invoke Lambda
resource "aws_lambda_permission" "allow_eventbridge_backup_testing" {
  provider      = aws.primary
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.backup_testing.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.backup_testing_schedule.arn
}

# CloudWatch metric for backup testing success
resource "aws_cloudwatch_metric_alarm" "backup_testing_failure" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-backup-testing-failure"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Sum"
  threshold           = "0"
  alarm_description   = "Backup testing failure detected"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]
  treat_missing_data  = "breaching"

  dimensions = {
    FunctionName = aws_lambda_function.backup_testing.function_name
  }

  tags = {
    Name = "${var.project_name}-backup-testing-failure"
  }
}

# CloudWatch metric for backup testing duration
resource "aws_cloudwatch_metric_alarm" "backup_testing_duration" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-backup-testing-duration"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "Duration"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Average"
  threshold           = "600000" # 10 minutes in milliseconds
  alarm_description   = "Backup testing taking too long"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.backup_testing.function_name
  }

  tags = {
    Name = "${var.project_name}-backup-testing-duration"
  }
}

# Manual backup testing EventBridge rule (can be triggered on-demand)
resource "aws_cloudwatch_event_rule" "manual_backup_testing" {
  provider      = aws.primary
  name          = "${var.project_name}-manual-backup-testing"
  description   = "Manual trigger for backup testing"
  event_pattern = jsonencode({
    source      = ["custom.backup.testing"]
    detail-type = ["Manual Backup Test"]
  })

  tags = {
    Name = "${var.project_name}-manual-backup-testing"
  }
}

# Manual backup testing target
resource "aws_cloudwatch_event_target" "manual_backup_testing_target" {
  provider  = aws.primary
  rule      = aws_cloudwatch_event_rule.manual_backup_testing.name
  target_id = "ManualBackupTestingTarget"
  arn       = aws_lambda_function.backup_testing.arn
}

# Permission for manual EventBridge to invoke Lambda
resource "aws_lambda_permission" "allow_manual_eventbridge_backup_testing" {
  provider      = aws.primary
  statement_id  = "AllowExecutionFromManualEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.backup_testing.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.manual_backup_testing.arn
}

# S3 bucket for backup testing reports
resource "aws_s3_bucket" "backup_testing_reports" {
  provider = aws.primary
  bucket   = "${var.project_name}-backup-testing-reports-${random_id.bucket_suffix.hex}"

  tags = {
    Name        = "${var.project_name}-backup-testing-reports"
    Environment = var.environment
    Purpose     = "Backup Testing Reports"
  }
}

# Backup testing reports S3 bucket encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "backup_testing_reports" {
  provider = aws.primary
  bucket   = aws_s3_bucket.backup_testing_reports.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Backup testing reports S3 bucket public access block
resource "aws_s3_bucket_public_access_block" "backup_testing_reports" {
  provider = aws.primary
  bucket   = aws_s3_bucket.backup_testing_reports.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Backup testing reports S3 bucket versioning
resource "aws_s3_bucket_versioning" "backup_testing_reports" {
  provider = aws.primary
  bucket   = aws_s3_bucket.backup_testing_reports.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Backup testing reports lifecycle configuration
resource "aws_s3_bucket_lifecycle_configuration" "backup_testing_reports" {
  provider = aws.primary
  bucket   = aws_s3_bucket.backup_testing_reports.id

  rule {
    id     = "backup_testing_reports_lifecycle"
    status = "Enabled"

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    expiration {
      days = 365
    }
  }
}

# Additional Lambda IAM policy for S3 access
resource "aws_iam_role_policy" "backup_testing_s3_policy" {
  provider = aws.primary
  name     = "${var.project_name}-backup-testing-s3-policy"
  role     = aws_iam_role.backup_testing_lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:GetObject"
        ]
        Resource = "${aws_s3_bucket.backup_testing_reports.arn}/*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = aws_s3_bucket.backup_testing_reports.arn
      }
    ]
  })
}