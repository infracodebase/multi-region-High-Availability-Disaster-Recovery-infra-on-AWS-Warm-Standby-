# Secure Security Groups with Least Privilege

# Security group for Application Load Balancer - Primary Region (Secure)
resource "aws_security_group" "primary_alb_secure" {
  provider    = aws.primary
  name        = "${var.project_name}-primary-alb-sg-secure"
  description = "Secure security group for ALB in primary region"
  vpc_id      = aws_vpc.primary.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description     = "HTTP to Frontend instances"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_frontend_secure.id]
  }

  egress {
    description     = "HTTPS to Frontend instances"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_frontend_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-primary-alb-sg-secure"
  }
}

# Security group for Application Load Balancer - Secondary Region (Secure)
resource "aws_security_group" "secondary_alb_secure" {
  provider    = aws.secondary
  name        = "${var.project_name}-secondary-alb-sg-secure"
  description = "Secure security group for ALB in secondary region"
  vpc_id      = aws_vpc.secondary.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description     = "HTTP to Frontend instances"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_frontend_secure.id]
  }

  egress {
    description     = "HTTPS to Frontend instances"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_frontend_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-secondary-alb-sg-secure"
  }
}

# Security group for Frontend EC2 instances - Primary Region (Secure)
resource "aws_security_group" "primary_frontend_secure" {
  provider    = aws.primary
  name        = "${var.project_name}-primary-frontend-sg-secure"
  description = "Secure security group for frontend instances in primary region"
  vpc_id      = aws_vpc.primary.id

  ingress {
    description     = "HTTP from ALB"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_alb_secure.id]
  }

  ingress {
    description     = "HTTPS from ALB"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_alb_secure.id]
  }

  egress {
    description     = "HTTP to Application servers"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_application_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP for package updates"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "DNS"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "NTP"
    from_port   = 123
    to_port     = 123
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-primary-frontend-sg-secure"
  }
}

# Security group for Frontend EC2 instances - Secondary Region (Secure)
resource "aws_security_group" "secondary_frontend_secure" {
  provider    = aws.secondary
  name        = "${var.project_name}-secondary-frontend-sg-secure"
  description = "Secure security group for frontend instances in secondary region"
  vpc_id      = aws_vpc.secondary.id

  ingress {
    description     = "HTTP from ALB"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_alb_secure.id]
  }

  ingress {
    description     = "HTTPS from ALB"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_alb_secure.id]
  }

  egress {
    description     = "HTTP to Application servers"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_application_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP for package updates"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "DNS"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "NTP"
    from_port   = 123
    to_port     = 123
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-secondary-frontend-sg-secure"
  }
}

# Security group for Application EC2 instances - Primary Region (Secure)
resource "aws_security_group" "primary_application_secure" {
  provider    = aws.primary
  name        = "${var.project_name}-primary-app-sg-secure"
  description = "Secure security group for application instances in primary region"
  vpc_id      = aws_vpc.primary.id

  ingress {
    description     = "Application port from Frontend"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_frontend_secure.id]
  }

  egress {
    description     = "MySQL to Database"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_database_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP for package updates"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "DNS"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "NTP"
    from_port   = 123
    to_port     = 123
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-primary-app-sg-secure"
  }
}

# Security group for Application EC2 instances - Secondary Region (Secure)
resource "aws_security_group" "secondary_application_secure" {
  provider    = aws.secondary
  name        = "${var.project_name}-secondary-app-sg-secure"
  description = "Secure security group for application instances in secondary region"
  vpc_id      = aws_vpc.secondary.id

  ingress {
    description     = "Application port from Frontend"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_frontend_secure.id]
  }

  egress {
    description     = "MySQL to Database"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_database_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP for package updates"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "DNS"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "NTP"
    from_port   = 123
    to_port     = 123
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-secondary-app-sg-secure"
  }
}

# Security group for Aurora Database - Primary Region (Secure)
resource "aws_security_group" "primary_database_secure" {
  provider    = aws.primary
  name        = "${var.project_name}-primary-db-sg-secure"
  description = "Secure security group for Aurora database in primary region"
  vpc_id      = aws_vpc.primary.id

  ingress {
    description     = "MySQL/Aurora from Application servers"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_application_secure.id]
  }

  ingress {
    description     = "MySQL/Aurora from Lambda (for rotation)"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.lambda_rotation.id]
  }

  # No egress rules needed for database security group
  # Database instances should not initiate outbound connections

  tags = {
    Name = "${var.project_name}-primary-db-sg-secure"
  }
}

# Security group for Aurora Database - Secondary Region (Secure)
resource "aws_security_group" "secondary_database_secure" {
  provider    = aws.secondary
  name        = "${var.project_name}-secondary-db-sg-secure"
  description = "Secure security group for Aurora database in secondary region"
  vpc_id      = aws_vpc.secondary.id

  ingress {
    description     = "MySQL/Aurora from Application servers"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_application_secure.id]
  }

  # No egress rules needed for database security group
  # Database instances should not initiate outbound connections

  tags = {
    Name = "${var.project_name}-secondary-db-sg-secure"
  }
}

# VPC Endpoint Security Group - Primary Region
resource "aws_security_group" "primary_vpc_endpoints" {
  provider    = aws.primary
  name        = "${var.project_name}-primary-vpc-endpoints-sg"
  description = "Security group for VPC endpoints in primary region"
  vpc_id      = aws_vpc.primary.id

  ingress {
    description     = "HTTPS from application instances"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_frontend_secure.id, aws_security_group.primary_application_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-primary-vpc-endpoints-sg"
  }
}

# VPC Endpoint Security Group - Secondary Region
resource "aws_security_group" "secondary_vpc_endpoints" {
  provider    = aws.secondary
  name        = "${var.project_name}-secondary-vpc-endpoints-sg"
  description = "Security group for VPC endpoints in secondary region"
  vpc_id      = aws_vpc.secondary.id

  ingress {
    description     = "HTTPS from application instances"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.secondary_frontend_secure.id, aws_security_group.secondary_application_secure.id]
  }

  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-secondary-vpc-endpoints-sg"
  }
}