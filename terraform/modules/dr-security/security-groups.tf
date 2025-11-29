# Security Groups with Least-Privilege Access

# Security Groups
resource "aws_security_group" "security_groups" {
  for_each = local.security_groups

  name_prefix = "${local.name_prefix}-${each.value.name_suffix}-"
  description = each.value.description
  vpc_id      = var.vpc_id

  # Dynamic ingress rules
  dynamic "ingress" {
    for_each = each.key == "application" ? local.application_ingress_with_ssh : each.value.ingress_rules
    content {
      description = ingress.value.description
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
    }
  }

  # Dynamic egress rules
  dynamic "egress" {
    for_each = each.value.egress_rules
    content {
      description = egress.value.description
      from_port   = egress.value.from_port
      to_port     = egress.value.to_port
      protocol    = egress.value.protocol
      cidr_blocks = egress.value.cidr_blocks
    }
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-${each.value.name_suffix}"
    Tier = each.value.name_suffix
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Security Group Rules for Cross-References
# Frontend to Application Security Group Reference
resource "aws_security_group_rule" "frontend_to_app" {
  type                     = "egress"
  from_port               = 8080
  to_port                 = 8080
  protocol                = "tcp"
  source_security_group_id = aws_security_group.security_groups["application"].id
  security_group_id       = aws_security_group.security_groups["frontend"].id
  description             = "Frontend to application tier on port 8080"
}

resource "aws_security_group_rule" "app_from_frontend" {
  type                     = "ingress"
  from_port               = 8080
  to_port                 = 8080
  protocol                = "tcp"
  source_security_group_id = aws_security_group.security_groups["frontend"].id
  security_group_id       = aws_security_group.security_groups["application"].id
  description             = "Application tier from frontend on port 8080"
}

# Application to Database Security Group Reference
resource "aws_security_group_rule" "app_to_database" {
  type                     = "egress"
  from_port               = var.aurora_port
  to_port                 = var.aurora_port
  protocol                = "tcp"
  source_security_group_id = aws_security_group.security_groups["database"].id
  security_group_id       = aws_security_group.security_groups["application"].id
  description             = "Application to database on port ${var.aurora_port}"
}

resource "aws_security_group_rule" "database_from_app" {
  type                     = "ingress"
  from_port               = var.aurora_port
  to_port                 = var.aurora_port
  protocol                = "tcp"
  source_security_group_id = aws_security_group.security_groups["application"].id
  security_group_id       = aws_security_group.security_groups["database"].id
  description             = "Database from application on port ${var.aurora_port}"
}

# Lambda to Database Security Group Reference (for backup testing)
resource "aws_security_group_rule" "lambda_to_database" {
  count = var.enable_backup_testing ? 1 : 0

  type                     = "egress"
  from_port               = var.aurora_port
  to_port                 = var.aurora_port
  protocol                = "tcp"
  source_security_group_id = aws_security_group.security_groups["database"].id
  security_group_id       = aws_security_group.security_groups["lambda"].id
  description             = "Lambda backup testing to database on port ${var.aurora_port}"
}

resource "aws_security_group_rule" "database_from_lambda" {
  count = var.enable_backup_testing ? 1 : 0

  type                     = "ingress"
  from_port               = var.aurora_port
  to_port                 = var.aurora_port
  protocol                = "tcp"
  source_security_group_id = aws_security_group.security_groups["lambda"].id
  security_group_id       = aws_security_group.security_groups["database"].id
  description             = "Database from Lambda backup testing on port ${var.aurora_port}"
}

# Additional HTTPS outbound rules for services
resource "aws_security_group_rule" "frontend_https_outbound" {
  type              = "egress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.security_groups["frontend"].id
  description       = "HTTPS outbound for AWS services"
}

resource "aws_security_group_rule" "lambda_dns_outbound" {
  count = var.enable_backup_testing ? 1 : 0

  type              = "egress"
  from_port         = 53
  to_port           = 53
  protocol          = "udp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.security_groups["lambda"].id
  description       = "DNS resolution for Lambda functions"
}

# Network ACL Rules for Additional Security Layer
resource "aws_network_acl" "security_nacl" {
  vpc_id     = var.vpc_id
  subnet_ids = concat(var.private_subnet_ids, var.database_subnet_ids)

  # Allow inbound HTTP/HTTPS from VPC
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = var.vpc_cidr_block
    from_port  = 80
    to_port    = 80
  }

  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = var.vpc_cidr_block
    from_port  = 443
    to_port    = 443
  }

  # Allow inbound application port from VPC
  ingress {
    protocol   = "tcp"
    rule_no    = 120
    action     = "allow"
    cidr_block = var.vpc_cidr_block
    from_port  = 8080
    to_port    = 8080
  }

  # Allow inbound database port from VPC
  ingress {
    protocol   = "tcp"
    rule_no    = 130
    action     = "allow"
    cidr_block = var.vpc_cidr_block
    from_port  = var.aurora_port
    to_port    = var.aurora_port
  }

  # Allow inbound ephemeral ports for return traffic
  ingress {
    protocol   = "tcp"
    rule_no    = 140
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  # SSH access if enabled
  dynamic "ingress" {
    for_each = var.allow_ssh_access ? [1] : []
    content {
      protocol   = "tcp"
      rule_no    = 150
      action     = "allow"
      cidr_block = var.vpc_cidr_block
      from_port  = 22
      to_port    = 22
    }
  }

  # Allow outbound traffic
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Deny all other inbound traffic
  ingress {
    protocol   = -1
    rule_no    = 999
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-security-nacl"
  })
}

# Security Group for VPC Endpoints
resource "aws_security_group" "vpc_endpoints" {
  name_prefix = "${local.name_prefix}-vpc-endpoints-"
  description = "Security group for VPC endpoints"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTPS from VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr_block]
  }

  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-vpc-endpoints"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# VPC Endpoints for Secure AWS Service Access
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = var.vpc_id
  service_name      = "com.amazonaws.${data.aws_region.current.name}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [] # Add your route table IDs here

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-s3-endpoint"
  })
}

resource "aws_vpc_endpoint" "secrets_manager" {
  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${data.aws_region.current.name}.secretsmanager"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.private_subnet_ids
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = "*"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:PrincipalVpc" = var.vpc_id
          }
        }
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-secretsmanager-endpoint"
  })
}

resource "aws_vpc_endpoint" "kms" {
  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${data.aws_region.current.name}.kms"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.private_subnet_ids
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-kms-endpoint"
  })
}