output "instance_id" {
  description = "FinOps EC2 instance ID."
  value       = module.compute.instance_id
}

output "bucket_id" {
  description = "FinOps S3 bucket name."
  value       = module.artifacts.bucket_id
}
