output "instance_id" {
  description = "Created EC2 instance ID."
  value       = aws_instance.this.id
}

output "security_group_id" {
  description = "Created security group ID."
  value       = aws_security_group.this.id
}
