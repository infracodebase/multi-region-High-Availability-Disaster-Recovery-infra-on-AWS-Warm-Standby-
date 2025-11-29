# Data source for latest Amazon Linux 2 AMI
data "aws_ami" "amazon_linux_primary" {
  provider    = aws.primary
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

data "aws_ami" "amazon_linux_secondary" {
  provider    = aws.secondary
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# IAM role for EC2 instances
resource "aws_iam_role" "ec2_role" {
  provider = aws.primary
  name     = "${var.project_name}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-ec2-role"
  }
}

# IAM instance profile for EC2 instances
resource "aws_iam_instance_profile" "ec2_profile" {
  provider = aws.primary
  name     = "${var.project_name}-ec2-profile"
  role     = aws_iam_role.ec2_role.name
}

# Copy the instance profile to secondary region
resource "aws_iam_role" "ec2_role_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-ec2-role"
  }
}

resource "aws_iam_instance_profile" "ec2_profile_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-ec2-profile"
  role     = aws_iam_role.ec2_role_secondary.name
}

# Attach policies to EC2 roles
resource "aws_iam_role_policy_attachment" "ec2_cloudwatch_primary" {
  provider   = aws.primary
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_primary" {
  provider   = aws.primary
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "ec2_cloudwatch_secondary" {
  provider   = aws.secondary
  role       = aws_iam_role.ec2_role_secondary.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_secondary" {
  provider   = aws.secondary
  role       = aws_iam_role.ec2_role_secondary.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Additional IAM policy for Secrets Manager access
resource "aws_iam_role_policy" "ec2_secrets_policy_primary" {
  provider = aws.primary
  name     = "${var.project_name}-ec2-secrets-policy"
  role     = aws_iam_role.ec2_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = [
          aws_secretsmanager_secret.aurora_primary.arn,
          aws_secretsmanager_secret.aurora_secondary.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = [
          aws_kms_key.secrets_primary.arn,
          aws_kms_key.secrets_secondary.arn
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy" "ec2_secrets_policy_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-ec2-secrets-policy"
  role     = aws_iam_role.ec2_role_secondary.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = [
          aws_secretsmanager_secret.aurora_primary.arn,
          aws_secretsmanager_secret.aurora_secondary.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = [
          aws_kms_key.secrets_primary.arn,
          aws_kms_key.secrets_secondary.arn
        ]
      }
    ]
  })
}

# Launch Template for Frontend servers - Primary Region
resource "aws_launch_template" "primary_frontend" {
  provider      = aws.primary
  name_prefix   = "${var.project_name}-primary-frontend-"
  image_id      = data.aws_ami.amazon_linux_primary.id
  instance_type = var.instance_type_frontend

  vpc_security_group_ids = [aws_security_group.primary_frontend_secure.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  user_data = base64encode(templatefile("${path.module}/userdata/frontend-secure.sh", {
    region       = var.primary_region
    project_name = var.project_name
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.project_name}-primary-frontend"
      Type = "Frontend"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Launch Template for Frontend servers - Secondary Region
resource "aws_launch_template" "secondary_frontend" {
  provider      = aws.secondary
  name_prefix   = "${var.project_name}-secondary-frontend-"
  image_id      = data.aws_ami.amazon_linux_secondary.id
  instance_type = var.instance_type_frontend

  vpc_security_group_ids = [aws_security_group.secondary_frontend_secure.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile_secondary.name
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  user_data = base64encode(templatefile("${path.module}/userdata/frontend-secure.sh", {
    region       = var.secondary_region
    project_name = var.project_name
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.project_name}-secondary-frontend"
      Type = "Frontend"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Launch Template for Application servers - Primary Region
resource "aws_launch_template" "primary_application" {
  provider      = aws.primary
  name_prefix   = "${var.project_name}-primary-app-"
  image_id      = data.aws_ami.amazon_linux_primary.id
  instance_type = var.instance_type_application

  vpc_security_group_ids = [aws_security_group.primary_application_secure.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  user_data = base64encode(templatefile("${path.module}/userdata/application-secure.sh", {
    region       = var.primary_region
    project_name = var.project_name
    db_endpoint  = aws_rds_cluster.primary.endpoint
    db_username  = var.db_master_username
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.project_name}-primary-application"
      Type = "Application"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Launch Template for Application servers - Secondary Region
resource "aws_launch_template" "secondary_application" {
  provider      = aws.secondary
  name_prefix   = "${var.project_name}-secondary-app-"
  image_id      = data.aws_ami.amazon_linux_secondary.id
  instance_type = var.instance_type_application

  vpc_security_group_ids = [aws_security_group.secondary_application_secure.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile_secondary.name
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  user_data = base64encode(templatefile("${path.module}/userdata/application-secure.sh", {
    region       = var.secondary_region
    project_name = var.project_name
    db_endpoint  = aws_rds_cluster.secondary.endpoint
    db_username  = var.db_master_username
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.project_name}-secondary-application"
      Type = "Application"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Auto Scaling Group for Frontend - Primary Region
resource "aws_autoscaling_group" "primary_frontend" {
  provider               = aws.primary
  name                   = "${var.project_name}-primary-frontend-asg"
  vpc_zone_identifier    = aws_subnet.primary_private[*].id
  target_group_arns      = [aws_lb_target_group.primary_frontend.arn]
  health_check_type      = "ELB"
  health_check_grace_period = 300
  min_size               = var.min_capacity_primary
  max_size               = var.max_capacity_primary
  desired_capacity       = var.min_capacity_primary

  launch_template {
    id      = aws_launch_template.primary_frontend.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-primary-frontend-asg"
    propagate_at_launch = true
  }

  tag {
    key                 = "Type"
    value               = "Frontend"
    propagate_at_launch = true
  }
}

# Auto Scaling Group for Frontend - Secondary Region (Warm Standby)
resource "aws_autoscaling_group" "secondary_frontend" {
  provider               = aws.secondary
  name                   = "${var.project_name}-secondary-frontend-asg"
  vpc_zone_identifier    = aws_subnet.secondary_private[*].id
  target_group_arns      = [aws_lb_target_group.secondary_frontend.arn]
  health_check_type      = "ELB"
  health_check_grace_period = 300
  min_size               = var.min_capacity_secondary
  max_size               = var.max_capacity_secondary
  desired_capacity       = var.min_capacity_secondary

  launch_template {
    id      = aws_launch_template.secondary_frontend.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-secondary-frontend-asg"
    propagate_at_launch = true
  }

  tag {
    key                 = "Type"
    value               = "Frontend"
    propagate_at_launch = true
  }
}

# Auto Scaling Group for Application - Primary Region
resource "aws_autoscaling_group" "primary_application" {
  provider            = aws.primary
  name                = "${var.project_name}-primary-app-asg"
  vpc_zone_identifier = aws_subnet.primary_private[*].id
  health_check_type   = "EC2"
  health_check_grace_period = 300
  min_size            = var.min_capacity_primary
  max_size            = var.max_capacity_primary
  desired_capacity    = var.min_capacity_primary

  launch_template {
    id      = aws_launch_template.primary_application.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-primary-application-asg"
    propagate_at_launch = true
  }

  tag {
    key                 = "Type"
    value               = "Application"
    propagate_at_launch = true
  }
}

# Auto Scaling Group for Application - Secondary Region (Warm Standby)
resource "aws_autoscaling_group" "secondary_application" {
  provider            = aws.secondary
  name                = "${var.project_name}-secondary-app-asg"
  vpc_zone_identifier = aws_subnet.secondary_private[*].id
  health_check_type   = "EC2"
  health_check_grace_period = 300
  min_size            = var.min_capacity_secondary
  max_size            = var.max_capacity_secondary
  desired_capacity    = var.min_capacity_secondary

  launch_template {
    id      = aws_launch_template.secondary_application.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-secondary-application-asg"
    propagate_at_launch = true
  }

  tag {
    key                 = "Type"
    value               = "Application"
    propagate_at_launch = true
  }
}

# Auto Scaling Policies for CPU-based scaling

# Scale Up Policy - Frontend Primary
resource "aws_autoscaling_policy" "frontend_scale_up_primary" {
  provider               = aws.primary
  name                   = "${var.project_name}-frontend-scale-up-primary"
  scaling_adjustment     = 1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.primary_frontend.name
}

# Scale Down Policy - Frontend Primary
resource "aws_autoscaling_policy" "frontend_scale_down_primary" {
  provider               = aws.primary
  name                   = "${var.project_name}-frontend-scale-down-primary"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.primary_frontend.name
}

# Scale Up Policy - Frontend Secondary
resource "aws_autoscaling_policy" "frontend_scale_up_secondary" {
  provider               = aws.secondary
  name                   = "${var.project_name}-frontend-scale-up-secondary"
  scaling_adjustment     = 2
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 180  # Faster scaling for disaster recovery
  autoscaling_group_name = aws_autoscaling_group.secondary_frontend.name
}

# Scale Down Policy - Frontend Secondary
resource "aws_autoscaling_policy" "frontend_scale_down_secondary" {
  provider               = aws.secondary
  name                   = "${var.project_name}-frontend-scale-down-secondary"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.secondary_frontend.name
}

# Scale Up Policy - Application Primary
resource "aws_autoscaling_policy" "application_scale_up_primary" {
  provider               = aws.primary
  name                   = "${var.project_name}-application-scale-up-primary"
  scaling_adjustment     = 1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.primary_application.name
}

# Scale Down Policy - Application Primary
resource "aws_autoscaling_policy" "application_scale_down_primary" {
  provider               = aws.primary
  name                   = "${var.project_name}-application-scale-down-primary"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.primary_application.name
}

# Scale Up Policy - Application Secondary
resource "aws_autoscaling_policy" "application_scale_up_secondary" {
  provider               = aws.secondary
  name                   = "${var.project_name}-application-scale-up-secondary"
  scaling_adjustment     = 2
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 180  # Faster scaling for disaster recovery
  autoscaling_group_name = aws_autoscaling_group.secondary_application.name
}

# Scale Down Policy - Application Secondary
resource "aws_autoscaling_policy" "application_scale_down_secondary" {
  provider               = aws.secondary
  name                   = "${var.project_name}-application-scale-down-secondary"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.secondary_application.name
}

# CloudWatch Alarms to trigger Auto Scaling policies

# High CPU Alarm - Frontend Primary
resource "aws_cloudwatch_metric_alarm" "frontend_high_cpu_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-frontend-high-cpu-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "120"
  statistic           = "Average"
  threshold           = "75"
  alarm_description   = "This metric monitors frontend CPU utilization for scaling up"
  alarm_actions       = [aws_autoscaling_policy.frontend_scale_up_primary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.primary_frontend.name
  }

  tags = {
    Name = "${var.project_name}-frontend-high-cpu-primary"
  }
}

# Low CPU Alarm - Frontend Primary
resource "aws_cloudwatch_metric_alarm" "frontend_low_cpu_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-frontend-low-cpu-primary"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "3"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "25"
  alarm_description   = "This metric monitors frontend CPU utilization for scaling down"
  alarm_actions       = [aws_autoscaling_policy.frontend_scale_down_primary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.primary_frontend.name
  }

  tags = {
    Name = "${var.project_name}-frontend-low-cpu-primary"
  }
}

# High CPU Alarm - Frontend Secondary (DR scaling)
resource "aws_cloudwatch_metric_alarm" "frontend_high_cpu_secondary" {
  provider            = aws.secondary
  alarm_name          = "${var.project_name}-frontend-high-cpu-secondary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"  # Faster response for DR
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "60"
  statistic           = "Average"
  threshold           = "60"  # Lower threshold for DR
  alarm_description   = "This metric monitors frontend CPU utilization for DR scaling up"
  alarm_actions       = [aws_autoscaling_policy.frontend_scale_up_secondary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.secondary_frontend.name
  }

  tags = {
    Name = "${var.project_name}-frontend-high-cpu-secondary"
  }
}

# Low CPU Alarm - Frontend Secondary
resource "aws_cloudwatch_metric_alarm" "frontend_low_cpu_secondary" {
  provider            = aws.secondary
  alarm_name          = "${var.project_name}-frontend-low-cpu-secondary"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "5"  # Slower scale down for DR
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "15"
  alarm_description   = "This metric monitors frontend CPU utilization for DR scaling down"
  alarm_actions       = [aws_autoscaling_policy.frontend_scale_down_secondary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.secondary_frontend.name
  }

  tags = {
    Name = "${var.project_name}-frontend-low-cpu-secondary"
  }
}

# High CPU Alarm - Application Primary
resource "aws_cloudwatch_metric_alarm" "application_high_cpu_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-application-high-cpu-primary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "120"
  statistic           = "Average"
  threshold           = "75"
  alarm_description   = "This metric monitors application CPU utilization for scaling up"
  alarm_actions       = [aws_autoscaling_policy.application_scale_up_primary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.primary_application.name
  }

  tags = {
    Name = "${var.project_name}-application-high-cpu-primary"
  }
}

# Low CPU Alarm - Application Primary
resource "aws_cloudwatch_metric_alarm" "application_low_cpu_primary" {
  provider            = aws.primary
  alarm_name          = "${var.project_name}-application-low-cpu-primary"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "3"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "25"
  alarm_description   = "This metric monitors application CPU utilization for scaling down"
  alarm_actions       = [aws_autoscaling_policy.application_scale_down_primary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.primary_application.name
  }

  tags = {
    Name = "${var.project_name}-application-low-cpu-primary"
  }
}

# High CPU Alarm - Application Secondary (DR scaling)
resource "aws_cloudwatch_metric_alarm" "application_high_cpu_secondary" {
  provider            = aws.secondary
  alarm_name          = "${var.project_name}-application-high-cpu-secondary"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"  # Faster response for DR
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "60"
  statistic           = "Average"
  threshold           = "60"  # Lower threshold for DR
  alarm_description   = "This metric monitors application CPU utilization for DR scaling up"
  alarm_actions       = [aws_autoscaling_policy.application_scale_up_secondary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.secondary_application.name
  }

  tags = {
    Name = "${var.project_name}-application-high-cpu-secondary"
  }
}

# Low CPU Alarm - Application Secondary
resource "aws_cloudwatch_metric_alarm" "application_low_cpu_secondary" {
  provider            = aws.secondary
  alarm_name          = "${var.project_name}-application-low-cpu-secondary"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "5"  # Slower scale down for DR
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "15"
  alarm_description   = "This metric monitors application CPU utilization for DR scaling down"
  alarm_actions       = [aws_autoscaling_policy.application_scale_down_secondary.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.secondary_application.name
  }

  tags = {
    Name = "${var.project_name}-application-low-cpu-secondary"
  }
}