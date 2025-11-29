# Data source for AZs in primary region
data "aws_availability_zones" "primary" {
  provider = aws.primary
  state    = "available"
}

# Data source for AZs in secondary region
data "aws_availability_zones" "secondary" {
  provider = aws.secondary
  state    = "available"
}

# VPC for primary region
resource "aws_vpc" "primary" {
  provider             = aws.primary
  cidr_block           = var.vpc_cidr_primary
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-primary-vpc"
  }
}

# VPC for secondary region
resource "aws_vpc" "secondary" {
  provider             = aws.secondary
  cidr_block           = var.vpc_cidr_secondary
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-secondary-vpc"
  }
}

# Internet Gateway for primary region
resource "aws_internet_gateway" "primary" {
  provider = aws.primary
  vpc_id   = aws_vpc.primary.id

  tags = {
    Name = "${var.project_name}-primary-igw"
  }
}

# Internet Gateway for secondary region
resource "aws_internet_gateway" "secondary" {
  provider = aws.secondary
  vpc_id   = aws_vpc.secondary.id

  tags = {
    Name = "${var.project_name}-secondary-igw"
  }
}

# Public subnets for primary region (for ALB)
resource "aws_subnet" "primary_public" {
  count                   = 2
  provider                = aws.primary
  vpc_id                  = aws_vpc.primary.id
  cidr_block              = cidrsubnet(var.vpc_cidr_primary, 8, count.index)
  availability_zone       = data.aws_availability_zones.primary.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-primary-public-${count.index + 1}"
    Type = "Public"
  }
}

# Private subnets for primary region (for EC2 instances)
resource "aws_subnet" "primary_private" {
  count             = 2
  provider          = aws.primary
  vpc_id            = aws_vpc.primary.id
  cidr_block        = cidrsubnet(var.vpc_cidr_primary, 8, count.index + 10)
  availability_zone = data.aws_availability_zones.primary.names[count.index]

  tags = {
    Name = "${var.project_name}-primary-private-${count.index + 1}"
    Type = "Private"
  }
}

# Database subnets for primary region
resource "aws_subnet" "primary_database" {
  count             = 2
  provider          = aws.primary
  vpc_id            = aws_vpc.primary.id
  cidr_block        = cidrsubnet(var.vpc_cidr_primary, 8, count.index + 20)
  availability_zone = data.aws_availability_zones.primary.names[count.index]

  tags = {
    Name = "${var.project_name}-primary-db-${count.index + 1}"
    Type = "Database"
  }
}

# Public subnets for secondary region
resource "aws_subnet" "secondary_public" {
  count                   = 2
  provider                = aws.secondary
  vpc_id                  = aws_vpc.secondary.id
  cidr_block              = cidrsubnet(var.vpc_cidr_secondary, 8, count.index)
  availability_zone       = data.aws_availability_zones.secondary.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-secondary-public-${count.index + 1}"
    Type = "Public"
  }
}

# Private subnets for secondary region
resource "aws_subnet" "secondary_private" {
  count             = 2
  provider          = aws.secondary
  vpc_id            = aws_vpc.secondary.id
  cidr_block        = cidrsubnet(var.vpc_cidr_secondary, 8, count.index + 10)
  availability_zone = data.aws_availability_zones.secondary.names[count.index]

  tags = {
    Name = "${var.project_name}-secondary-private-${count.index + 1}"
    Type = "Private"
  }
}

# Database subnets for secondary region
resource "aws_subnet" "secondary_database" {
  count             = 2
  provider          = aws.secondary
  vpc_id            = aws_vpc.secondary.id
  cidr_block        = cidrsubnet(var.vpc_cidr_secondary, 8, count.index + 20)
  availability_zone = data.aws_availability_zones.secondary.names[count.index]

  tags = {
    Name = "${var.project_name}-secondary-db-${count.index + 1}"
    Type = "Database"
  }
}

# NAT Gateway EIPs for primary region
resource "aws_eip" "primary_nat" {
  count    = 2
  provider = aws.primary
  domain   = "vpc"

  tags = {
    Name = "${var.project_name}-primary-nat-eip-${count.index + 1}"
  }

  depends_on = [aws_internet_gateway.primary]
}

# NAT Gateway EIPs for secondary region
resource "aws_eip" "secondary_nat" {
  count    = 2
  provider = aws.secondary
  domain   = "vpc"

  tags = {
    Name = "${var.project_name}-secondary-nat-eip-${count.index + 1}"
  }

  depends_on = [aws_internet_gateway.secondary]
}

# NAT Gateways for primary region
resource "aws_nat_gateway" "primary" {
  count         = 2
  provider      = aws.primary
  allocation_id = aws_eip.primary_nat[count.index].id
  subnet_id     = aws_subnet.primary_public[count.index].id

  tags = {
    Name = "${var.project_name}-primary-nat-${count.index + 1}"
  }

  depends_on = [aws_internet_gateway.primary]
}

# NAT Gateways for secondary region
resource "aws_nat_gateway" "secondary" {
  count         = 2
  provider      = aws.secondary
  allocation_id = aws_eip.secondary_nat[count.index].id
  subnet_id     = aws_subnet.secondary_public[count.index].id

  tags = {
    Name = "${var.project_name}-secondary-nat-${count.index + 1}"
  }

  depends_on = [aws_internet_gateway.secondary]
}

# Route tables for primary region
resource "aws_route_table" "primary_public" {
  provider = aws.primary
  vpc_id   = aws_vpc.primary.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.primary.id
  }

  tags = {
    Name = "${var.project_name}-primary-public-rt"
  }
}

resource "aws_route_table" "primary_private" {
  count    = 2
  provider = aws.primary
  vpc_id   = aws_vpc.primary.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.primary[count.index].id
  }

  tags = {
    Name = "${var.project_name}-primary-private-rt-${count.index + 1}"
  }
}

# Route tables for secondary region
resource "aws_route_table" "secondary_public" {
  provider = aws.secondary
  vpc_id   = aws_vpc.secondary.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.secondary.id
  }

  tags = {
    Name = "${var.project_name}-secondary-public-rt"
  }
}

resource "aws_route_table" "secondary_private" {
  count    = 2
  provider = aws.secondary
  vpc_id   = aws_vpc.secondary.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.secondary[count.index].id
  }

  tags = {
    Name = "${var.project_name}-secondary-private-rt-${count.index + 1}"
  }
}

# Route table associations for primary region
resource "aws_route_table_association" "primary_public" {
  count          = 2
  provider       = aws.primary
  subnet_id      = aws_subnet.primary_public[count.index].id
  route_table_id = aws_route_table.primary_public.id
}

resource "aws_route_table_association" "primary_private" {
  count          = 2
  provider       = aws.primary
  subnet_id      = aws_subnet.primary_private[count.index].id
  route_table_id = aws_route_table.primary_private[count.index].id
}

# Route table associations for secondary region
resource "aws_route_table_association" "secondary_public" {
  count          = 2
  provider       = aws.secondary
  subnet_id      = aws_subnet.secondary_public[count.index].id
  route_table_id = aws_route_table.secondary_public.id
}

resource "aws_route_table_association" "secondary_private" {
  count          = 2
  provider       = aws.secondary
  subnet_id      = aws_subnet.secondary_private[count.index].id
  route_table_id = aws_route_table.secondary_private[count.index].id
}