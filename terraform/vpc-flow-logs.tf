# VPC Flow Logs for Primary Region
resource "aws_flow_log" "primary_vpc" {
  provider        = aws.primary
  iam_role_arn    = aws_iam_role.flow_log_primary.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_log_primary.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.primary.id

  tags = {
    Name = "${var.project_name}-primary-vpc-flow-logs"
  }
}

# VPC Flow Logs for Secondary Region
resource "aws_flow_log" "secondary_vpc" {
  provider        = aws.secondary
  iam_role_arn    = aws_iam_role.flow_log_secondary.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_log_secondary.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.secondary.id

  tags = {
    Name = "${var.project_name}-secondary-vpc-flow-logs"
  }
}

# CloudWatch Log Group for VPC Flow Logs - Primary
resource "aws_cloudwatch_log_group" "vpc_flow_log_primary" {
  provider          = aws.primary
  name              = "/aws/vpc/flowlogs/${var.project_name}-primary"
  retention_in_days = 30

  tags = {
    Name = "${var.project_name}-primary-vpc-flow-log-group"
  }
}

# CloudWatch Log Group for VPC Flow Logs - Secondary
resource "aws_cloudwatch_log_group" "vpc_flow_log_secondary" {
  provider          = aws.secondary
  name              = "/aws/vpc/flowlogs/${var.project_name}-secondary"
  retention_in_days = 30

  tags = {
    Name = "${var.project_name}-secondary-vpc-flow-log-group"
  }
}

# IAM Role for VPC Flow Logs - Primary
resource "aws_iam_role" "flow_log_primary" {
  provider = aws.primary
  name     = "${var.project_name}-flow-log-role-primary"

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

  tags = {
    Name = "${var.project_name}-flow-log-role-primary"
  }
}

# IAM Role for VPC Flow Logs - Secondary
resource "aws_iam_role" "flow_log_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-flow-log-role-secondary"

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

  tags = {
    Name = "${var.project_name}-flow-log-role-secondary"
  }
}

# IAM Policy for VPC Flow Logs - Primary
resource "aws_iam_role_policy" "flow_log_primary" {
  provider = aws.primary
  name     = "${var.project_name}-flow-log-policy-primary"
  role     = aws_iam_role.flow_log_primary.id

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
        Resource = "arn:aws:logs:${var.primary_region}:${data.aws_caller_identity.current.account_id}:*"
      }
    ]
  })
}

# IAM Policy for VPC Flow Logs - Secondary
resource "aws_iam_role_policy" "flow_log_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-flow-log-policy-secondary"
  role     = aws_iam_role.flow_log_secondary.id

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
        Resource = "arn:aws:logs:${var.secondary_region}:${data.aws_caller_identity.secondary.account_id}:*"
      }
    ]
  })
}

# Flow Logs for Database Subnets - Primary
resource "aws_flow_log" "primary_database_subnets" {
  count           = length(aws_subnet.primary_database)
  provider        = aws.primary
  iam_role_arn    = aws_iam_role.flow_log_primary.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_log_primary.arn
  traffic_type    = "ALL"
  subnet_id       = aws_subnet.primary_database[count.index].id

  tags = {
    Name = "${var.project_name}-primary-db-subnet-${count.index + 1}-flow-logs"
  }
}

# Flow Logs for Database Subnets - Secondary
resource "aws_flow_log" "secondary_database_subnets" {
  count           = length(aws_subnet.secondary_database)
  provider        = aws.secondary
  iam_role_arn    = aws_iam_role.flow_log_secondary.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_log_secondary.arn
  traffic_type    = "ALL"
  subnet_id       = aws_subnet.secondary_database[count.index].id

  tags = {
    Name = "${var.project_name}-secondary-db-subnet-${count.index + 1}-flow-logs"
  }
}

# CloudWatch Metric Filter for Suspicious Activity - Primary
resource "aws_cloudwatch_log_metric_filter" "suspicious_activity_primary" {
  provider       = aws.primary
  name           = "${var.project_name}-suspicious-activity-primary"
  log_group_name = aws_cloudwatch_log_group.vpc_flow_log_primary.name
  pattern        = "[version, account, eni, source, destination, srcport, destport=\"22\", protocol=\"6\", packets, bytes, windowstart, windowend, action=\"REJECT\"]"

  metric_transformation {
    name      = "SuspiciousSSHActivity"
    namespace = "VPCFlowLogs/Security"
    value     = "1"
  }
}

# CloudWatch Metric Filter for Suspicious Activity - Secondary
resource "aws_cloudwatch_log_metric_filter" "suspicious_activity_secondary" {
  provider       = aws.secondary
  name           = "${var.project_name}-suspicious-activity-secondary"
  log_group_name = aws_cloudwatch_log_group.vpc_flow_log_secondary.name
  pattern        = "[version, account, eni, source, destination, srcport, destport=\"22\", protocol=\"6\", packets, bytes, windowstart, windowend, action=\"REJECT\"]"

  metric_transformation {
    name      = "SuspiciousSSHActivity"
    namespace = "VPCFlowLogs/Security"
    value     = "1"
  }
}

# CloudWatch Alarm for Suspicious Activity - Primary
resource "aws_cloudwatch_metric_alarm" "suspicious_activity_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-suspicious-ssh-activity-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "SuspiciousSSHActivity"
  namespace           = "VPCFlowLogs/Security"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "This metric monitors suspicious SSH activity in primary VPC"
  alarm_actions       = [aws_sns_topic.security_alerts_primary.arn]

  tags = {
    Name = "${var.project_name}-suspicious-ssh-alarm-primary"
  }
}

# CloudWatch Alarm for Suspicious Activity - Secondary
resource "aws_cloudwatch_metric_alarm" "suspicious_activity_secondary" {
  provider            = aws.secondary
  alarm_name          = "${var.project_name}-suspicious-ssh-activity-secondary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "SuspiciousSSHActivity"
  namespace           = "VPCFlowLogs/Security"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "This metric monitors suspicious SSH activity in secondary VPC"
  alarm_actions       = [aws_sns_topic.security_alerts_secondary.arn]

  tags = {
    Name = "${var.project_name}-suspicious-ssh-alarm-secondary"
  }
}