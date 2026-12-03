output "vpc_id" {
  description = "Platform VPC ID."
  value       = module.network.vpc_id
}

output "subnet_ids" {
  description = "Platform public subnet IDs."
  value       = module.network.subnet_ids
}

output "security_group_id" {
  description = "Platform web security group ID."
  value       = module.network.security_group_id
}
