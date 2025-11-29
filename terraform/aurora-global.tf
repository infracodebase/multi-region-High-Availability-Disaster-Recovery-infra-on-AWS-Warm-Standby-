# DB Subnet Group for Primary Region
resource "aws_db_subnet_group" "primary" {
  provider   = aws.primary
  name       = "${var.project_name}-primary-db-subnet-group"
  subnet_ids = aws_subnet.primary_database[*].id

  tags = {
    Name = "${var.project_name}-primary-db-subnet-group"
  }
}

# Custom DB Cluster Parameter Group for security hardening - Primary
resource "aws_rds_cluster_parameter_group" "primary" {
  provider    = aws.primary
  family      = "aurora-mysql8.0"
  name        = "${var.project_name}-primary-cluster-params"
  description = "Aurora cluster parameter group for security hardening"

  parameter {
    name  = "general_log"
    value = "1"
  }

  parameter {
    name  = "slow_query_log"
    value = "1"
  }

  parameter {
    name  = "long_query_time"
    value = "2"
  }

  parameter {
    name  = "log_queries_not_using_indexes"
    value = "1"
  }

  parameter {
    name  = "server_audit_logging"
    value = "1"
  }

  parameter {
    name  = "server_audit_events"
    value = "CONNECT,QUERY,QUERY_DCL,QUERY_DDL,QUERY_DML,TABLE"
  }

  tags = {
    Name = "${var.project_name}-primary-cluster-params"
  }
}

# Custom DB Parameter Group for instances - Primary
resource "aws_db_parameter_group" "primary" {
  provider = aws.primary
  family   = "aurora-mysql8.0"
  name     = "${var.project_name}-primary-instance-params"

  parameter {
    name  = "innodb_file_per_table"
    value = "1"
  }

  parameter {
    name  = "max_connections"
    value = "2000"
  }

  tags = {
    Name = "${var.project_name}-primary-instance-params"
  }
}

# DB Subnet Group for Secondary Region
resource "aws_db_subnet_group" "secondary" {
  provider   = aws.secondary
  name       = "${var.project_name}-secondary-db-subnet-group"
  subnet_ids = aws_subnet.secondary_database[*].id

  tags = {
    Name = "${var.project_name}-secondary-db-subnet-group"
  }
}

# Aurora Global Cluster
resource "aws_rds_global_cluster" "global" {
  provider                      = aws.primary
  global_cluster_identifier    = "${var.project_name}-global-cluster"
  engine                        = "aurora-mysql"
  engine_version               = var.aurora_engine_version
  database_name                = "appdb"
  deletion_protection          = true
  storage_encrypted            = true
  backup_retention_period      = 7
  source_db_cluster_identifier = aws_rds_cluster.primary.identifier

  depends_on = [aws_rds_cluster_instance.primary]

  tags = {
    Name = "${var.project_name}-global-cluster"
  }
}

# Primary Aurora Cluster
resource "aws_rds_cluster" "primary" {
  provider                = aws.primary
  cluster_identifier      = "${var.project_name}-primary-cluster"
  engine                  = "aurora-mysql"
  engine_version          = var.aurora_engine_version
  database_name           = "appdb"
  master_username         = jsondecode(data.aws_secretsmanager_secret_version.aurora_master_password.secret_string)["username"]
  master_password         = jsondecode(data.aws_secretsmanager_secret_version.aurora_master_password.secret_string)["password"]
  db_subnet_group_name    = aws_db_subnet_group.primary.name
  vpc_security_group_ids  = [aws_security_group.primary_database_secure.id]
  backup_retention_period = 7
  preferred_backup_window = "03:00-04:00"
  skip_final_snapshot     = false
  final_snapshot_identifier = "${var.project_name}-primary-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
  storage_encrypted       = true
  kms_key_id             = aws_kms_key.aurora_primary.arn
  deletion_protection     = true

  # Enable enhanced monitoring
  enabled_cloudwatch_logs_exports = ["audit", "error", "general", "slowquery"]

  # Database parameter group for security hardening
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.primary.name

  # Enable backtrack for point-in-time recovery
  backtrack_window = 72

  tags = {
    Name = "${var.project_name}-primary-cluster"
  }

  lifecycle {
    ignore_changes = [final_snapshot_identifier]
  }

  depends_on = [aws_secretsmanager_secret_version.aurora_master_password]
}

# IAM role for RDS Enhanced Monitoring
resource "aws_iam_role" "rds_monitoring" {
  provider = aws.primary
  name     = "${var.project_name}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-rds-monitoring-role"
  }
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  provider   = aws.primary
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# Primary Aurora Cluster Instances
resource "aws_rds_cluster_instance" "primary" {
  count              = 2
  provider           = aws.primary
  identifier         = "${var.project_name}-primary-instance-${count.index + 1}"
  cluster_identifier = aws_rds_cluster.primary.id
  instance_class     = var.aurora_instance_class
  engine             = aws_rds_cluster.primary.engine
  engine_version     = aws_rds_cluster.primary.engine_version

  performance_insights_enabled          = true
  performance_insights_kms_key_id      = aws_kms_key.aurora_primary.arn
  performance_insights_retention_period = 7
  monitoring_interval                   = 60
  monitoring_role_arn                   = aws_iam_role.rds_monitoring.arn

  # Database parameter group
  db_parameter_group_name = aws_db_parameter_group.primary.name

  tags = {
    Name = "${var.project_name}-primary-instance-${count.index + 1}"
  }
}

# Custom DB Cluster Parameter Group - Secondary
resource "aws_rds_cluster_parameter_group" "secondary" {
  provider    = aws.secondary
  family      = "aurora-mysql8.0"
  name        = "${var.project_name}-secondary-cluster-params"
  description = "Aurora cluster parameter group for security hardening"

  parameter {
    name  = "general_log"
    value = "1"
  }

  parameter {
    name  = "slow_query_log"
    value = "1"
  }

  parameter {
    name  = "long_query_time"
    value = "2"
  }

  parameter {
    name  = "log_queries_not_using_indexes"
    value = "1"
  }

  parameter {
    name  = "server_audit_logging"
    value = "1"
  }

  parameter {
    name  = "server_audit_events"
    value = "CONNECT,QUERY,QUERY_DCL,QUERY_DDL,QUERY_DML,TABLE"
  }

  tags = {
    Name = "${var.project_name}-secondary-cluster-params"
  }
}

# Custom DB Parameter Group - Secondary
resource "aws_db_parameter_group" "secondary" {
  provider = aws.secondary
  family   = "aurora-mysql8.0"
  name     = "${var.project_name}-secondary-instance-params"

  parameter {
    name  = "innodb_file_per_table"
    value = "1"
  }

  parameter {
    name  = "max_connections"
    value = "2000"
  }

  tags = {
    Name = "${var.project_name}-secondary-instance-params"
  }
}

# IAM role for RDS Enhanced Monitoring - Secondary
resource "aws_iam_role" "rds_monitoring_secondary" {
  provider = aws.secondary
  name     = "${var.project_name}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-rds-monitoring-role"
  }
}

resource "aws_iam_role_policy_attachment" "rds_monitoring_secondary" {
  provider   = aws.secondary
  role       = aws_iam_role.rds_monitoring_secondary.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# Secondary Aurora Cluster (Global Database)
resource "aws_rds_cluster" "secondary" {
  provider                = aws.secondary
  cluster_identifier      = "${var.project_name}-secondary-cluster"
  engine                  = "aurora-mysql"
  engine_version          = var.aurora_engine_version
  db_subnet_group_name    = aws_db_subnet_group.secondary.name
  vpc_security_group_ids  = [aws_security_group.secondary_database_secure.id]
  backup_retention_period = 7
  preferred_backup_window = "03:00-04:00"
  skip_final_snapshot     = false
  final_snapshot_identifier = "${var.project_name}-secondary-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
  storage_encrypted       = true
  kms_key_id             = aws_kms_key.aurora_secondary.arn
  deletion_protection     = true

  # Connect to global cluster
  global_cluster_identifier = aws_rds_global_cluster.global.id

  # Enable enhanced monitoring
  enabled_cloudwatch_logs_exports = ["audit", "error", "general", "slowquery"]

  # Database parameter group for security hardening
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.secondary.name

  depends_on = [aws_rds_global_cluster.global]

  tags = {
    Name = "${var.project_name}-secondary-cluster"
  }

  lifecycle {
    ignore_changes = [
      final_snapshot_identifier,
      master_password,
      master_username
    ]
  }
}

# Secondary Aurora Cluster Instance (Minimal for warm standby)
resource "aws_rds_cluster_instance" "secondary" {
  provider           = aws.secondary
  identifier         = "${var.project_name}-secondary-instance-1"
  cluster_identifier = aws_rds_cluster.secondary.id
  instance_class     = var.aurora_instance_class
  engine             = aws_rds_cluster.secondary.engine
  engine_version     = aws_rds_cluster.secondary.engine_version

  performance_insights_enabled          = true
  performance_insights_kms_key_id      = aws_kms_key.aurora_secondary.arn
  performance_insights_retention_period = 7
  monitoring_interval                   = 60
  monitoring_role_arn                   = aws_iam_role.rds_monitoring_secondary.arn

  # Database parameter group
  db_parameter_group_name = aws_db_parameter_group.secondary.name

  tags = {
    Name = "${var.project_name}-secondary-instance-1"
  }
}