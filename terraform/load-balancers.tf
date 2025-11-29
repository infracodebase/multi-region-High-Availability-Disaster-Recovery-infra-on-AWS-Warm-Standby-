# Application Load Balancer - Primary Region
resource "aws_lb" "primary" {
  provider           = aws.primary
  name               = "${var.project_name}-primary-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.primary_alb_secure.id]
  subnets            = aws_subnet.primary_public[*].id

  enable_deletion_protection = false

  access_logs {
    bucket  = aws_s3_bucket.primary_alb_logs.bucket
    prefix  = "alb-logs"
    enabled = true
  }

  tags = {
    Name = "${var.project_name}-primary-alb"
  }

  depends_on = [aws_s3_bucket_policy.primary_alb_logs]
}

# Application Load Balancer - Secondary Region
resource "aws_lb" "secondary" {
  provider           = aws.secondary
  name               = "${var.project_name}-secondary-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.secondary_alb_secure.id]
  subnets            = aws_subnet.secondary_public[*].id

  enable_deletion_protection = false

  access_logs {
    bucket  = aws_s3_bucket.secondary_alb_logs.bucket
    prefix  = "alb-logs"
    enabled = true
  }

  tags = {
    Name = "${var.project_name}-secondary-alb"
  }

  depends_on = [aws_s3_bucket_policy.secondary_alb_logs]
}

# Target Group for Frontend - Primary Region
resource "aws_lb_target_group" "primary_frontend" {
  provider = aws.primary
  name     = "${var.project_name}-primary-frontend-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.primary.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = {
    Name = "${var.project_name}-primary-frontend-tg"
  }
}

# Target Group for Frontend - Secondary Region
resource "aws_lb_target_group" "secondary_frontend" {
  provider = aws.secondary
  name     = "${var.project_name}-secondary-frontend-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.secondary.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = {
    Name = "${var.project_name}-secondary-frontend-tg"
  }
}

# HTTPS Listener - Primary Region
resource "aws_lb_listener" "primary_https" {
  provider          = aws.primary
  load_balancer_arn = aws_lb.primary.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS-1-2-2017-01"
  certificate_arn   = aws_acm_certificate_validation.primary.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.primary_frontend.arn
  }

  tags = {
    Name = "${var.project_name}-primary-https-listener"
  }
}

# HTTP to HTTPS Redirect - Primary Region
resource "aws_lb_listener" "primary_http_redirect" {
  provider          = aws.primary
  load_balancer_arn = aws_lb.primary.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }

  tags = {
    Name = "${var.project_name}-primary-http-redirect"
  }
}

# HTTPS Listener - Secondary Region
resource "aws_lb_listener" "secondary_https" {
  provider          = aws.secondary
  load_balancer_arn = aws_lb.secondary.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS-1-2-2017-01"
  certificate_arn   = aws_acm_certificate_validation.secondary.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.secondary_frontend.arn
  }

  tags = {
    Name = "${var.project_name}-secondary-https-listener"
  }
}

# HTTP to HTTPS Redirect - Secondary Region
resource "aws_lb_listener" "secondary_http_redirect" {
  provider          = aws.secondary
  load_balancer_arn = aws_lb.secondary.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }

  tags = {
    Name = "${var.project_name}-secondary-http-redirect"
  }
}

# S3 bucket for ALB access logs - Primary Region
resource "aws_s3_bucket" "primary_alb_logs" {
  provider = aws.primary
  bucket   = "${var.project_name}-primary-alb-logs-${random_string.bucket_suffix.result}"

  tags = {
    Name = "${var.project_name}-primary-alb-logs"
  }
}

# S3 bucket for ALB access logs - Secondary Region
resource "aws_s3_bucket" "secondary_alb_logs" {
  provider = aws.secondary
  bucket   = "${var.project_name}-secondary-alb-logs-${random_string.bucket_suffix.result}"

  tags = {
    Name = "${var.project_name}-secondary-alb-logs"
  }
}

# Random string for bucket naming
resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
  upper   = false
}

# S3 bucket public access block - Primary
resource "aws_s3_bucket_public_access_block" "primary_alb_logs" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_alb_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 bucket public access block - Secondary
resource "aws_s3_bucket_public_access_block" "secondary_alb_logs" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_alb_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 bucket encryption - Primary
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_alb_logs" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_alb_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_primary.arn
    }
    bucket_key_enabled = true
  }
}

# S3 bucket encryption - Secondary
resource "aws_s3_bucket_server_side_encryption_configuration" "secondary_alb_logs" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_alb_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_secondary.arn
    }
    bucket_key_enabled = true
  }
}

# S3 bucket versioning - Primary
resource "aws_s3_bucket_versioning" "primary_alb_logs" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_alb_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

# S3 bucket versioning - Secondary
resource "aws_s3_bucket_versioning" "secondary_alb_logs" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_alb_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

# S3 bucket lifecycle configuration - Primary
resource "aws_s3_bucket_lifecycle_configuration" "primary_alb_logs" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_alb_logs.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    transition {
      days          = 180
      storage_class = "DEEP_ARCHIVE"
    }

    expiration {
      days = 365
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# S3 bucket lifecycle configuration - Secondary
resource "aws_s3_bucket_lifecycle_configuration" "secondary_alb_logs" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_alb_logs.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    transition {
      days          = 180
      storage_class = "DEEP_ARCHIVE"
    }

    expiration {
      days = 365
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# S3 bucket notification for security monitoring - Primary
resource "aws_s3_bucket_notification" "primary_alb_logs" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_alb_logs.id

  cloudwatch_configuration {
    cloudwatch_configuration_id = "log-monitoring"
    events                      = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_s3_bucket_policy.primary_alb_logs]
}

# S3 bucket notification for security monitoring - Secondary
resource "aws_s3_bucket_notification" "secondary_alb_logs" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_alb_logs.id

  cloudwatch_configuration {
    cloudwatch_configuration_id = "log-monitoring"
    events                      = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_s3_bucket_policy.secondary_alb_logs]
}

# Data source for ALB service account
data "aws_elb_service_account" "primary" {
  provider = aws.primary
}

data "aws_elb_service_account" "secondary" {
  provider = aws.secondary
}

# S3 bucket policy for ALB logs - Primary
resource "aws_s3_bucket_policy" "primary_alb_logs" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_alb_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = data.aws_elb_service_account.primary.arn
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.primary_alb_logs.arn}/*"
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.primary_alb_logs.arn}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl" = "bucket-owner-full-control"
          }
        }
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:GetBucketAcl"
        Resource = aws_s3_bucket.primary_alb_logs.arn
      }
    ]
  })
}

# S3 bucket policy for ALB logs - Secondary
resource "aws_s3_bucket_policy" "secondary_alb_logs" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_alb_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = data.aws_elb_service_account.secondary.arn
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.secondary_alb_logs.arn}/*"
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.secondary_alb_logs.arn}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl" = "bucket-owner-full-control"
          }
        }
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:GetBucketAcl"
        Resource = aws_s3_bucket.secondary_alb_logs.arn
      }
    ]
  })
}