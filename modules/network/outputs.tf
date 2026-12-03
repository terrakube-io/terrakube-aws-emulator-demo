output "vpc_id" {
  description = "ID of the created VPC."
  value       = aws_vpc.this.id
}

output "internet_gateway_id" {
  description = "ID of the created Internet Gateway."
  value       = aws_internet_gateway.this.id
}

output "subnet_ids" {
  description = "IDs of the created public subnets."
  value       = aws_subnet.public[*].id
}

output "security_group_id" {
  description = "ID of the created web security group."
  value       = aws_security_group.web.id
}
