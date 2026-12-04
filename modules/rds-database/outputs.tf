output "db_instance_id" {
  description = "RDS DB instance identifier/ID."
  value       = aws_db_instance.this.id
}

output "db_instance_arn" {
  description = "RDS DB instance ARN."
  value       = aws_db_instance.this.arn
}

output "db_endpoint" {
  description = "RDS DB connection endpoint."
  value       = aws_db_instance.this.endpoint
}
