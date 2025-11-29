# Automated Backup Testing Infrastructure

# S3 Bucket for Backup Test Reports
resource "aws_s3_bucket" "backup_testing_reports" {
  count = var.enable_backup_testing ? 1 : 0

  bucket = "${local.name_prefix}-backup-testing-reports-${random_id.backup_bucket_suffix[0].hex}"

  tags = merge(local.common_tags, {
    Name    = "${local.name_prefix}-backup-testing-reports"
    Purpose = "BackupTesting"
  })
}

resource "random_id" "backup_bucket_suffix" {
  count       = var.enable_backup_testing ? 1 : 0
  byte_length = 4
}

# S3 Bucket Encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "backup_testing_reports" {
  count = var.enable_backup_testing ? 1 : 0

  bucket = aws_s3_bucket.backup_testing_reports[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.security.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# S3 Bucket Versioning
resource "aws_s3_bucket_versioning" "backup_testing_reports" {
  count = var.enable_backup_testing ? 1 : 0

  bucket = aws_s3_bucket.backup_testing_reports[0].id
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 Bucket Public Access Block
resource "aws_s3_bucket_public_access_block" "backup_testing_reports" {
  count = var.enable_backup_testing ? 1 : 0

  bucket = aws_s3_bucket.backup_testing_reports[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket Lifecycle Configuration
resource "aws_s3_bucket_lifecycle_configuration" "backup_testing_reports" {
  count = var.enable_backup_testing ? 1 : 0

  bucket = aws_s3_bucket.backup_testing_reports[0].id

  rule {
    id     = "backup_test_retention"
    status = "Enabled"

    expiration {
      days = var.backup_test_retention_days
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

# IAM Role for Backup Testing Lambda
resource "aws_iam_role" "backup_testing_lambda" {
  count = var.enable_backup_testing ? 1 : 0

  name = "${local.name_prefix}-backup-testing-lambda-role"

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

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-backup-testing-lambda-role"
  })
}

# IAM Policy for Backup Testing Lambda
resource "aws_iam_role_policy" "backup_testing_lambda" {
  count = var.enable_backup_testing ? 1 : 0

  name = "${local.name_prefix}-backup-testing-lambda-policy"
  role = aws_iam_role.backup_testing_lambda[0].id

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
          "rds:DescribeDBInstances",
          "rds:RestoreDBClusterFromSnapshot",
          "rds:CreateDBInstance",
          "rds:DeleteDBInstance",
          "rds:DeleteDBCluster",
          "rds:AddTagsToResource",
          "rds:ListTagsForResource"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:GetObject"
        ]
        Resource = "${aws_s3_bucket.backup_testing_reports[0].arn}/*"
      },
      {
        Effect = "Allow"
        Action = [
          "sns:Publish"
        ]
        Resource = aws_sns_topic.security_alerts.arn
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:GenerateDataKey"
        ]
        Resource = aws_kms_key.security.arn
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface"
        ]
        Resource = "*"
      }
    ]
  })
}

# Attach AWS Lambda Basic Execution Role
resource "aws_iam_role_policy_attachment" "backup_testing_lambda_basic" {
  count = var.enable_backup_testing ? 1 : 0

  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
  role       = aws_iam_role.backup_testing_lambda[0].name
}

# CloudWatch Log Group for Lambda
resource "aws_cloudwatch_log_group" "backup_testing_lambda" {
  count = var.enable_backup_testing ? 1 : 0

  name              = "/aws/lambda/${local.name_prefix}-backup-testing"
  retention_in_days = var.cloudwatch_log_retention_days
  kms_key_id        = aws_kms_key.security.arn

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-backup-testing-logs"
  })
}

# Lambda Function for Backup Testing
resource "aws_lambda_function" "backup_testing" {
  count = var.enable_backup_testing ? 1 : 0

  filename         = "${path.module}/lambda/backup_testing.zip"
  function_name    = "${local.name_prefix}-backup-testing"
  role            = aws_iam_role.backup_testing_lambda[0].arn
  handler         = "backup_testing.handler"
  source_code_hash = data.archive_file.backup_testing_lambda[0].output_base64sha256
  runtime         = "python3.9"
  timeout         = 900 # 15 minutes

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.security_groups["lambda"].id]
  }

  environment {
    variables = {
      PRIMARY_REGION         = var.primary_region
      PROJECT_NAME           = var.project_name
      PRIMARY_CLUSTER_ID     = var.aurora_cluster_identifier
      SNS_TOPIC_ARN         = aws_sns_topic.security_alerts.arn
      DB_SUBNET_GROUP       = "${var.project_name}-db-subnet-group" # This should be passed as a variable
      SECURITY_GROUP_ID     = aws_security_group.security_groups["database"].id
      SECRET_ARN            = "arn:aws:secretsmanager:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:secret:${var.project_name}/aurora/master"
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.backup_testing_lambda_basic,
    aws_cloudwatch_log_group.backup_testing_lambda
  ]

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-backup-testing"
  })
}

# Lambda Function Code Archive
data "archive_file" "backup_testing_lambda" {
  count = var.enable_backup_testing ? 1 : 0

  type        = "zip"
  output_path = "${path.module}/lambda/backup_testing.zip"

  source {
    content = templatefile("${path.module}/lambda/backup_testing.py", {
      project_name = var.project_name
    })
    filename = "backup_testing.py"
  }
}

# EventBridge Rule for Scheduled Backup Testing
resource "aws_cloudwatch_event_rule" "backup_testing_schedule" {
  count = var.enable_backup_testing ? 1 : 0

  name                = "${local.name_prefix}-backup-testing-schedule"
  description         = "Scheduled execution of backup testing"
  schedule_expression = var.backup_testing_schedule

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-backup-testing-schedule"
  })
}

# EventBridge Target for Lambda
resource "aws_cloudwatch_event_target" "backup_testing_lambda" {
  count = var.enable_backup_testing ? 1 : 0

  rule      = aws_cloudwatch_event_rule.backup_testing_schedule[0].name
  target_id = "BackupTestingLambdaTarget"
  arn       = aws_lambda_function.backup_testing[0].arn
}

# Lambda Permission for EventBridge
resource "aws_lambda_permission" "allow_eventbridge" {
  count = var.enable_backup_testing ? 1 : 0

  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.backup_testing[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.backup_testing_schedule[0].arn
}

# CloudWatch Alarms for Backup Testing
resource "aws_cloudwatch_metric_alarm" "backup_testing_failures" {
  count = var.enable_backup_testing ? 1 : 0

  alarm_name          = "${local.name_prefix}-backup-testing-failures"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Sum"
  threshold           = "0"
  alarm_description   = "This metric monitors backup testing failures"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  dimensions = {
    FunctionName = aws_lambda_function.backup_testing[0].function_name
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-backup-testing-failures"
  })
}

resource "aws_cloudwatch_metric_alarm" "backup_testing_duration" {
  count = var.enable_backup_testing ? 1 : 0

  alarm_name          = "${local.name_prefix}-backup-testing-duration"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "Duration"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Average"
  threshold           = "600000" # 10 minutes in milliseconds
  alarm_description   = "This metric monitors backup testing duration"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  dimensions = {
    FunctionName = aws_lambda_function.backup_testing[0].function_name
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-backup-testing-duration"
  })
}

# CloudWatch Dashboard Widget for Backup Testing
resource "aws_cloudwatch_dashboard" "backup_testing" {
  count = var.enable_backup_testing ? 1 : 0

  dashboard_name = "${local.name_prefix}-backup-testing-dashboard"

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
            ["AWS/Lambda", "Duration", "FunctionName", aws_lambda_function.backup_testing[0].function_name],
            [".", "Errors", ".", "."],
            [".", "Invocations", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Backup Testing Lambda Metrics"
          period  = 300
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 6
        width  = 24
        height = 6

        properties = {
          query   = "SOURCE '/aws/lambda/${aws_lambda_function.backup_testing[0].function_name}'\n| fields @timestamp, @message\n| sort @timestamp desc\n| limit 50"
          region  = data.aws_region.current.name
          title   = "Recent Backup Test Logs"
          view    = "table"
        }
      }
    ]
  })
}

# SNS Topic Subscription for Backup Testing Alerts
resource "aws_sns_topic_subscription" "backup_testing_email" {
  count = var.enable_backup_testing ? 1 : 0

  topic_arn = aws_sns_topic.security_alerts.arn
  protocol  = "email"
  endpoint  = var.notification_email

  filter_policy = jsonencode({
    alert_type = ["Backup Test"]
  })
}