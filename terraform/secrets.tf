# Generate a random password for Aurora master user
resource "random_password" "aurora_master_password" {
  length  = 16
  special = true
}

# Store the database master password in Secrets Manager
resource "aws_secretsmanager_secret" "aurora_master_password" {
  provider                = aws.primary
  name                    = "${var.project_name}-aurora-master-password"
  description             = "Master password for Aurora Global Database"
  kms_key_id             = aws_kms_key.secrets_primary.arn
  recovery_window_in_days = 7

  tags = {
    Name        = "${var.project_name}-aurora-master-password"
    Environment = var.environment
  }
}

# Store the password value
resource "aws_secretsmanager_secret_version" "aurora_master_password" {
  provider  = aws.primary
  secret_id = aws_secretsmanager_secret.aurora_master_password.id

  secret_string = jsonencode({
    username = var.db_master_username
    password = random_password.aurora_master_password.result
  })
}

# Lambda function for secret rotation (basic setup)
data "archive_file" "rotation_lambda" {
  type        = "zip"
  output_path = "${path.module}/rotation_lambda.zip"

  source {
    content = <<EOF
import json
import boto3
import logging

logger = logging.getLogger()
logger.setLevel(logging.INFO)

def lambda_handler(event, context):
    # Basic rotation logic would go here
    # This is a placeholder for production implementation
    logger.info("Secret rotation triggered")

    return {
        'statusCode': 200,
        'body': json.dumps('Rotation completed')
    }
EOF
    filename = "lambda_function.py"
  }
}

# IAM role for Lambda rotation function
resource "aws_iam_role" "rotation_lambda_role" {
  provider = aws.primary
  name     = "${var.project_name}-rotation-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-rotation-lambda-role"
  }
}

# IAM policy for rotation Lambda
resource "aws_iam_role_policy" "rotation_lambda_policy" {
  provider = aws.primary
  name     = "${var.project_name}-rotation-lambda-policy"
  role     = aws_iam_role.rotation_lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue",
          "secretsmanager:UpdateSecretVersionStage"
        ]
        Resource = aws_secretsmanager_secret.aurora_master_password.arn
      },
      {
        Effect = "Allow"
        Action = [
          "rds:DescribeDBClusters",
          "rds:ModifyDBCluster"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = aws_kms_key.secrets_primary.arn
      }
    ]
  })
}

# Lambda function for rotation
resource "aws_lambda_function" "rotation_lambda" {
  provider         = aws.primary
  filename         = data.archive_file.rotation_lambda.output_path
  function_name    = "${var.project_name}-secret-rotation"
  role            = aws_iam_role.rotation_lambda_role.arn
  handler         = "lambda_function.lambda_handler"
  source_code_hash = data.archive_file.rotation_lambda.output_base64sha256
  runtime         = "python3.9"
  timeout         = 60

  vpc_config {
    subnet_ids         = aws_subnet.primary_private[*].id
    security_group_ids = [aws_security_group.lambda_rotation.id]
  }

  environment {
    variables = {
      SECRETS_MANAGER_ENDPOINT = "https://secretsmanager.${var.primary_region}.amazonaws.com"
    }
  }

  tags = {
    Name = "${var.project_name}-secret-rotation"
  }
}

# Security group for rotation Lambda
resource "aws_security_group" "lambda_rotation" {
  provider    = aws.primary
  name        = "${var.project_name}-lambda-rotation-sg"
  description = "Security group for secret rotation Lambda"
  vpc_id      = aws_vpc.primary.id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS for AWS API calls"
  }

  egress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.primary_database.id]
    description     = "MySQL to Aurora cluster"
  }

  tags = {
    Name = "${var.project_name}-lambda-rotation-sg"
  }
}

# Enable automatic rotation (optional - uncomment if needed)
# resource "aws_secretsmanager_secret_rotation" "aurora_master_password" {
#   provider            = aws.primary
#   secret_id           = aws_secretsmanager_secret.aurora_master_password.id
#   rotation_lambda_arn = aws_lambda_function.rotation_lambda.arn
#
#   rotation_rules {
#     automatically_after_days = 30
#   }
# }

# Data source to read the secret
data "aws_secretsmanager_secret_version" "aurora_master_password" {
  provider  = aws.primary
  secret_id = aws_secretsmanager_secret.aurora_master_password.id

  depends_on = [aws_secretsmanager_secret_version.aurora_master_password]
}