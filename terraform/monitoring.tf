# SNS Topics for Alerts

# SNS Topic for Security Alerts - Primary Region
resource "aws_sns_topic" "security_alerts_primary" {
  provider = aws.primary
  name     = "${var.project_name}-security-alerts-primary"

  tags = {
    Name = "${var.project_name}-security-alerts-primary"
  }
}

# SNS Topic for Security Alerts - Secondary Region
resource "aws_sns_topic" "security_alerts_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-security-alerts-secondary"

  tags = {
    Name = "${var.project_name}-security-alerts-secondary"
  }
}

# SNS Topic for Infrastructure Alerts - Primary Region
resource "aws_sns_topic" "infrastructure_alerts_primary" {
  provider = aws.primary
  name     = "${var.project_name}-infrastructure-alerts-primary"

  tags = {
    Name = "${var.project_name}-infrastructure-alerts-primary"
  }
}

# SNS Topic for Infrastructure Alerts - Secondary Region
resource "aws_sns_topic" "infrastructure_alerts_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-infrastructure-alerts-secondary"

  tags = {
    Name = "${var.project_name}-infrastructure-alerts-secondary"
  }
}

# SNS Topic Policies for Security Services

# SNS Topic Policy for Security Alerts - Primary Region
resource "aws_sns_topic_policy" "security_alerts_primary" {
  provider = aws.primary
  arn      = aws_sns_topic.security_alerts_primary.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEventBridgePublish"
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.security_alerts_primary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowGuardDutyPublish"
        Effect = "Allow"
        Principal = {
          Service = "guardduty.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.security_alerts_primary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowSecurityHubPublish"
        Effect = "Allow"
        Principal = {
          Service = "securityhub.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.security_alerts_primary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# SNS Topic Policy for Security Alerts - Secondary Region
resource "aws_sns_topic_policy" "security_alerts_secondary" {
  provider = aws.secondary
  arn      = aws_sns_topic.security_alerts_secondary.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEventBridgePublish"
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.security_alerts_secondary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowGuardDutyPublish"
        Effect = "Allow"
        Principal = {
          Service = "guardduty.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.security_alerts_secondary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowSecurityHubPublish"
        Effect = "Allow"
        Principal = {
          Service = "securityhub.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.security_alerts_secondary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# SNS Topic Policy for Infrastructure Alerts - Primary Region
resource "aws_sns_topic_policy" "infrastructure_alerts_primary" {
  provider = aws.primary
  arn      = aws_sns_topic.infrastructure_alerts_primary.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudWatchPublish"
        Effect = "Allow"
        Principal = {
          Service = "cloudwatch.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.infrastructure_alerts_primary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowEventBridgePublish"
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.infrastructure_alerts_primary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# SNS Topic Policy for Infrastructure Alerts - Secondary Region
resource "aws_sns_topic_policy" "infrastructure_alerts_secondary" {
  provider = aws.secondary
  arn      = aws_sns_topic.infrastructure_alerts_secondary.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudWatchPublish"
        Effect = "Allow"
        Principal = {
          Service = "cloudwatch.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.infrastructure_alerts_secondary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowEventBridgePublish"
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.infrastructure_alerts_secondary.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Data source for current AWS account
data "aws_caller_identity" "current" {}

# CloudWatch Alarms for ALB - Primary Region

# ALB Target Response Time
resource "aws_cloudwatch_metric_alarm" "alb_response_time_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-alb-high-response-time-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Average"
  threshold           = "1.0"
  alarm_description   = "This metric monitors ALB target response time"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  dimensions = {
    LoadBalancer = aws_lb.primary.arn_suffix
  }

  tags = {
    Name = "${var.project_name}-alb-response-time-primary"
  }
}

# ALB 5XX Error Count
resource "aws_cloudwatch_metric_alarm" "alb_5xx_errors_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-alb-5xx-errors-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "HTTPCode_ELB_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Sum"
  threshold           = "10"
  alarm_description   = "This metric monitors ALB 5XX errors"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  dimensions = {
    LoadBalancer = aws_lb.primary.arn_suffix
  }

  tags = {
    Name = "${var.project_name}-alb-5xx-errors-primary"
  }
}

# CloudWatch Alarms for Aurora - Primary Region

# Aurora CPU Utilization
resource "aws_cloudwatch_metric_alarm" "aurora_cpu_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-aurora-high-cpu-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors Aurora CPU utilization"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  dimensions = {
    DBClusterIdentifier = aws_rds_cluster.primary.cluster_identifier
  }

  tags = {
    Name = "${var.project_name}-aurora-cpu-primary"
  }
}

# Aurora Database Connections
resource "aws_cloudwatch_metric_alarm" "aurora_connections_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-aurora-high-connections-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "1600"  # 80% of max_connections (2000)
  alarm_description   = "This metric monitors Aurora database connections"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  dimensions = {
    DBClusterIdentifier = aws_rds_cluster.primary.cluster_identifier
  }

  tags = {
    Name = "${var.project_name}-aurora-connections-primary"
  }
}

# Aurora Replica Lag
resource "aws_cloudwatch_metric_alarm" "aurora_replica_lag_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-aurora-replica-lag-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "AuroraReplicaLag"
  namespace           = "AWS/RDS"
  period              = "60"
  statistic           = "Average"
  threshold           = "1000"  # 1 second lag
  alarm_description   = "This metric monitors Aurora replica lag"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  dimensions = {
    DBInstanceIdentifier = aws_rds_cluster_instance.primary[1].identifier
  }

  tags = {
    Name = "${var.project_name}-aurora-replica-lag-primary"
  }
}

# CloudWatch Alarms for EC2 Auto Scaling - Primary Region

# Auto Scaling Group Average CPU
resource "aws_cloudwatch_metric_alarm" "asg_cpu_frontend_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-asg-frontend-high-cpu-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors frontend ASG CPU utilization"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.primary_frontend.name
  }

  tags = {
    Name = "${var.project_name}-asg-frontend-cpu-primary"
  }
}

# Auto Scaling Group Average CPU for Application
resource "aws_cloudwatch_metric_alarm" "asg_cpu_application_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-asg-application-high-cpu-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors application ASG CPU utilization"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.primary_application.name
  }

  tags = {
    Name = "${var.project_name}-asg-application-cpu-primary"
  }
}

# CloudWatch Dashboard - Primary Region
resource "aws_cloudwatch_dashboard" "main_primary" {
  provider       = aws.primary
  dashboard_name = "${var.project_name}-dashboard-primary"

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
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", aws_lb.primary.arn_suffix],
            [".", "TargetResponseTime", ".", "."],
            [".", "HTTPCode_ELB_5XX_Count", ".", "."],
            [".", "HTTPCode_ELB_4XX_Count", ".", "."]
          ]
          period = 300
          stat   = "Sum"
          region = var.primary_region
          title  = "Application Load Balancer Metrics"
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
            ["AWS/RDS", "CPUUtilization", "DBClusterIdentifier", aws_rds_cluster.primary.cluster_identifier],
            [".", "DatabaseConnections", ".", "."],
            [".", "FreeLocalStorage", ".", "."],
            [".", "AuroraReplicaLag", "DBInstanceIdentifier", aws_rds_cluster_instance.primary[1].identifier]
          ]
          period = 300
          stat   = "Average"
          region = var.primary_region
          title  = "Aurora Database Metrics"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 12
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", aws_autoscaling_group.primary_frontend.name],
            [".", ".", ".", aws_autoscaling_group.primary_application.name]
          ]
          period = 300
          stat   = "Average"
          region = var.primary_region
          title  = "EC2 Auto Scaling Group Metrics"
        }
      }
    ]
  })
}

# Similar alarms for secondary region (abbreviated for space)
resource "aws_cloudwatch_metric_alarm" "alb_response_time_secondary" {
  provider            = aws.secondary
  alarm_name          = "${var.project_name}-alb-high-response-time-secondary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Average"
  threshold           = "1.0"
  alarm_description   = "This metric monitors ALB target response time"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_secondary.arn]

  dimensions = {
    LoadBalancer = aws_lb.secondary.arn_suffix
  }

  tags = {
    Name = "${var.project_name}-alb-response-time-secondary"
  }
}

# CloudWatch Log Groups for Application Logs
resource "aws_cloudwatch_log_group" "application_logs_primary" {
  provider          = aws.primary
  name              = "/aws/ec2/application/${var.project_name}-primary"
  retention_in_days = 30

  tags = {
    Name = "${var.project_name}-application-logs-primary"
  }
}

resource "aws_cloudwatch_log_group" "application_logs_secondary" {
  provider          = aws.secondary
  name              = "/aws/ec2/application/${var.project_name}-secondary"
  retention_in_days = 30

  tags = {
    Name = "${var.project_name}-application-logs-secondary"
  }
}

# CloudWatch Log Stream for Frontend Logs
resource "aws_cloudwatch_log_stream" "frontend_logs_primary" {
  provider       = aws.primary
  name           = "${var.project_name}-frontend-stream"
  log_group_name = aws_cloudwatch_log_group.application_logs_primary.name
}

# CloudWatch Log Stream for Application Logs
resource "aws_cloudwatch_log_stream" "application_logs_stream_primary" {
  provider       = aws.primary
  name           = "${var.project_name}-application-stream"
  log_group_name = aws_cloudwatch_log_group.application_logs_primary.name
}

# CloudWatch Log Metric Filter for Application Errors
resource "aws_cloudwatch_log_metric_filter" "application_errors_primary" {
  provider       = aws.primary
  name           = "${var.project_name}-application-errors-primary"
  log_group_name = aws_cloudwatch_log_group.application_logs_primary.name
  pattern        = "ERROR"

  metric_transformation {
    name      = "ApplicationErrors"
    namespace = "CustomApplication/Errors"
    value     = "1"
  }
}

# CloudWatch Alarm for Application Errors
resource "aws_cloudwatch_metric_alarm" "application_errors_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-application-errors-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "ApplicationErrors"
  namespace           = "CustomApplication/Errors"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "This metric monitors application error count"
  alarm_actions       = [aws_sns_topic.infrastructure_alerts_primary.arn]

  tags = {
    Name = "${var.project_name}-application-errors-primary"
  }
}

# EventBridge Rule for Aurora Failover Events
resource "aws_cloudwatch_event_rule" "aurora_failover_primary" {
  provider    = aws.primary
  name        = "${var.project_name}-aurora-failover-primary"
  description = "Capture Aurora failover events"

  event_pattern = jsonencode({
    source      = ["aws.rds"]
    detail-type = ["RDS DB Cluster Event"]
    detail = {
      EventCategories = ["failover"]
      SourceId        = [aws_rds_cluster.primary.cluster_identifier]
    }
  })
}

# EventBridge Target for Aurora Failover
resource "aws_cloudwatch_event_target" "aurora_failover_sns_primary" {
  provider  = aws.primary
  rule      = aws_cloudwatch_event_rule.aurora_failover_primary.name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts_primary.arn
}

# X-Ray Tracing for Application Performance Monitoring
resource "aws_xray_sampling_rule" "application_sampling" {
  rule_name      = "${var.project_name}-application-sampling"
  priority       = 9000
  version        = 1
  reservoir_size = 1
  fixed_rate     = 0.1
  url_path       = "*"
  host           = "*"
  http_method    = "*"
  service_type   = "*"
  service_name   = "*"
  resource_arn   = "*"

  tags = {
    Name = "${var.project_name}-xray-sampling"
  }
}