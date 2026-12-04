output "db_instance_id" {
  description = "RDS DB instance identifier."
  value       = module.rds_database.db_instance_id
}

output "db_endpoint" {
  description = "RDS DB connection endpoint."
  value       = module.rds_database.db_endpoint
}
