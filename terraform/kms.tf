# KMS Key for RDS Aurora encryption - Primary Region
resource "aws_kms_key" "aurora_primary" {
  provider                = aws.primary
  description             = "KMS key for Aurora cluster encryption in primary region"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow use of the key for RDS"
        Effect = "Allow"
        Principal = {
          Service = "rds.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-aurora-primary-key"
  }
}

# KMS Key for RDS Aurora encryption - Secondary Region
resource "aws_kms_key" "aurora_secondary" {
  provider                = aws.secondary
  description             = "KMS key for Aurora cluster encryption in secondary region"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow use of the key for RDS"
        Effect = "Allow"
        Principal = {
          Service = "rds.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-aurora-secondary-key"
  }
}

# KMS Key for S3 encryption - Primary Region
resource "aws_kms_key" "s3_primary" {
  provider                = aws.primary
  description             = "KMS key for S3 bucket encryption in primary region"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow use of the key for S3"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-s3-primary-key"
  }
}

# KMS Key for S3 encryption - Secondary Region
resource "aws_kms_key" "s3_secondary" {
  provider                = aws.secondary
  description             = "KMS key for S3 bucket encryption in secondary region"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow use of the key for S3"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-s3-secondary-key"
  }
}

# KMS Key for Secrets Manager - Primary Region
resource "aws_kms_key" "secrets_primary" {
  provider                = aws.primary
  description             = "KMS key for Secrets Manager in primary region"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow use of the key for Secrets Manager"
        Effect = "Allow"
        Principal = {
          Service = "secretsmanager.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-secrets-primary-key"
  }
}

# KMS Key aliases for easier management
resource "aws_kms_alias" "aurora_primary" {
  provider      = aws.primary
  name          = "alias/${var.project_name}-aurora-primary"
  target_key_id = aws_kms_key.aurora_primary.key_id
}

resource "aws_kms_alias" "aurora_secondary" {
  provider      = aws.secondary
  name          = "alias/${var.project_name}-aurora-secondary"
  target_key_id = aws_kms_key.aurora_secondary.key_id
}

resource "aws_kms_alias" "s3_primary" {
  provider      = aws.primary
  name          = "alias/${var.project_name}-s3-primary"
  target_key_id = aws_kms_key.s3_primary.key_id
}

resource "aws_kms_alias" "s3_secondary" {
  provider      = aws.secondary
  name          = "alias/${var.project_name}-s3-secondary"
  target_key_id = aws_kms_key.s3_secondary.key_id
}

resource "aws_kms_alias" "secrets_primary" {
  provider      = aws.primary
  name          = "alias/${var.project_name}-secrets-primary"
  target_key_id = aws_kms_key.secrets_primary.key_id
}

# Data sources
data "aws_caller_identity" "current" {}

data "aws_caller_identity" "secondary" {
  provider = aws.secondary
}