variable "environment" {
  type        = string
  description = "Environment name"
  default     = "production"
}

variable "project_name" {
  type        = string
  description = "Project name for resource naming"
  default     = "warm-standby-dr"
}

variable "primary_region" {
  type        = string
  description = "Primary AWS region"
  default     = "us-east-1"
}

variable "secondary_region" {
  type        = string
  description = "Secondary AWS region for DR"
  default     = "us-west-2"
}

variable "domain_name" {
  type        = string
  description = "Domain name for the application"
  default     = "example.com"
}

variable "vpc_cidr_primary" {
  type        = string
  description = "CIDR block for primary region VPC"
  default     = "10.1.0.0/16"
}

variable "vpc_cidr_secondary" {
  type        = string
  description = "CIDR block for secondary region VPC"
  default     = "10.2.0.0/16"
}

variable "availability_zones_primary" {
  type        = list(string)
  description = "Availability zones for primary region"
  default     = ["us-east-1a", "us-east-1b"]
}

variable "availability_zones_secondary" {
  type        = list(string)
  description = "Availability zones for secondary region"
  default     = ["us-west-2a", "us-west-2b"]
}

variable "db_master_username" {
  type        = string
  description = "Master username for Aurora database"
  default     = "admin"
  sensitive   = true
}

variable "db_master_password" {
  type        = string
  description = "Master password for Aurora database"
  sensitive   = true
}

variable "instance_type_frontend" {
  type        = string
  description = "EC2 instance type for frontend servers"
  default     = "t3.medium"
}

variable "instance_type_application" {
  type        = string
  description = "EC2 instance type for application servers"
  default     = "t3.large"
}

variable "aurora_engine_version" {
  type        = string
  description = "Aurora MySQL engine version"
  default     = "8.0.mysql_aurora.3.02.0"
}

variable "aurora_instance_class" {
  type        = string
  description = "Aurora instance class"
  default     = "db.r6g.large"
}

variable "min_capacity_primary" {
  type        = number
  description = "Minimum capacity for Auto Scaling Groups in primary region"
  default     = 2
}

variable "max_capacity_primary" {
  type        = number
  description = "Maximum capacity for Auto Scaling Groups in primary region"
  default     = 10
}

variable "min_capacity_secondary" {
  type        = number
  description = "Minimum capacity for Auto Scaling Groups in secondary region (warm standby)"
  default     = 1
}

variable "max_capacity_secondary" {
  type        = number
  description = "Maximum capacity for Auto Scaling Groups in secondary region"
  default     = 8
}