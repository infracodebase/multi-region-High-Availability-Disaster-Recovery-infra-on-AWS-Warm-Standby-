output "primary_vpc_id" {
  description = "ID of the primary VPC"
  value       = aws_vpc.primary.id
}

output "secondary_vpc_id" {
  description = "ID of the secondary VPC"
  value       = aws_vpc.secondary.id
}

output "primary_alb_dns_name" {
  description = "DNS name of the primary region ALB"
  value       = aws_lb.primary.dns_name
}

output "secondary_alb_dns_name" {
  description = "DNS name of the secondary region ALB"
  value       = aws_lb.secondary.dns_name
}

output "primary_aurora_endpoint" {
  description = "Aurora cluster endpoint for primary region"
  value       = aws_rds_cluster.primary.endpoint
  sensitive   = true
}

output "secondary_aurora_endpoint" {
  description = "Aurora cluster endpoint for secondary region"
  value       = aws_rds_cluster.secondary.endpoint
  sensitive   = true
}

output "aurora_global_cluster_id" {
  description = "Aurora global cluster identifier"
  value       = aws_rds_global_cluster.global.id
}

output "route53_zone_id" {
  description = "Route53 hosted zone ID"
  value       = aws_route53_zone.main.zone_id
}

output "route53_name_servers" {
  description = "Route53 name servers"
  value       = aws_route53_zone.main.name_servers
}

output "primary_region" {
  description = "Primary AWS region"
  value       = var.primary_region
}

output "secondary_region" {
  description = "Secondary AWS region"
  value       = var.secondary_region
}

output "application_url" {
  description = "Application URL with failover"
  value       = "http://${var.domain_name}"
}

output "primary_health_check_id" {
  description = "Primary region health check ID"
  value       = aws_route53_health_check.primary.id
}

output "secondary_health_check_id" {
  description = "Secondary region health check ID"
  value       = aws_route53_health_check.secondary.id
}