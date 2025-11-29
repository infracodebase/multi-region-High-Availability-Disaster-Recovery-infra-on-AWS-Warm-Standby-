# Route 53 Hosted Zone (assumes domain already exists or will be created)
resource "aws_route53_zone" "main" {
  provider = aws.route53
  name     = var.domain_name

  tags = {
    Name = "${var.project_name}-hosted-zone"
  }
}

# Health check for primary region ALB
resource "aws_route53_health_check" "primary" {
  provider                        = aws.route53
  fqdn                            = aws_lb.primary.dns_name
  port                            = 80
  type                            = "HTTP"
  resource_path                   = "/health"
  failure_threshold               = "3"
  request_interval                = "30"
  cloudwatch_logs_region          = var.primary_region
  cloudwatch_alarm_region         = var.primary_region
  insufficient_data_health_status = "Failure"

  tags = {
    Name = "${var.project_name}-primary-health-check"
  }
}

# Health check for secondary region ALB
resource "aws_route53_health_check" "secondary" {
  provider                        = aws.route53
  fqdn                            = aws_lb.secondary.dns_name
  port                            = 80
  type                            = "HTTP"
  resource_path                   = "/health"
  failure_threshold               = "3"
  request_interval                = "30"
  cloudwatch_logs_region          = var.secondary_region
  cloudwatch_alarm_region         = var.secondary_region
  insufficient_data_health_status = "Failure"

  tags = {
    Name = "${var.project_name}-secondary-health-check"
  }
}

# Primary region DNS record (failover primary)
resource "aws_route53_record" "primary" {
  provider = aws.route53
  zone_id  = aws_route53_zone.main.zone_id
  name     = var.domain_name
  type     = "A"

  set_identifier = "primary"

  failover_routing_policy {
    type = "PRIMARY"
  }

  alias {
    name                   = aws_lb.primary.dns_name
    zone_id                = aws_lb.primary.zone_id
    evaluate_target_health = true
  }

  health_check_id = aws_route53_health_check.primary.id
}

# Secondary region DNS record (failover secondary)
resource "aws_route53_record" "secondary" {
  provider = aws.route53
  zone_id  = aws_route53_zone.main.zone_id
  name     = var.domain_name
  type     = "A"

  set_identifier = "secondary"

  failover_routing_policy {
    type = "SECONDARY"
  }

  alias {
    name                   = aws_lb.secondary.dns_name
    zone_id                = aws_lb.secondary.zone_id
    evaluate_target_health = true
  }

  health_check_id = aws_route53_health_check.secondary.id
}

# WWW subdomain records for completeness
resource "aws_route53_record" "www_primary" {
  provider = aws.route53
  zone_id  = aws_route53_zone.main.zone_id
  name     = "www.${var.domain_name}"
  type     = "A"

  set_identifier = "www-primary"

  failover_routing_policy {
    type = "PRIMARY"
  }

  alias {
    name                   = aws_lb.primary.dns_name
    zone_id                = aws_lb.primary.zone_id
    evaluate_target_health = true
  }

  health_check_id = aws_route53_health_check.primary.id
}

resource "aws_route53_record" "www_secondary" {
  provider = aws.route53
  zone_id  = aws_route53_zone.main.zone_id
  name     = "www.${var.domain_name}"
  type     = "A"

  set_identifier = "www-secondary"

  failover_routing_policy {
    type = "SECONDARY"
  }

  alias {
    name                   = aws_lb.secondary.dns_name
    zone_id                = aws_lb.secondary.zone_id
    evaluate_target_health = true
  }

  health_check_id = aws_route53_health_check.secondary.id
}