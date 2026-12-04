output "instance_id" {
  description = "EC2 instance ID."
  value       = module.ec2_service.instance_id
}

output "security_group_id" {
  description = "EC2 service security group ID."
  value       = module.ec2_service.security_group_id
}
