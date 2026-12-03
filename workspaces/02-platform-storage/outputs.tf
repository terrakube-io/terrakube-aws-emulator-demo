output "bucket_id" {
  description = "Created S3 bucket name."
  value       = module.storage_bucket.bucket_id
}

output "bucket_arn" {
  description = "Created S3 bucket ARN."
  value       = module.storage_bucket.bucket_arn
}
