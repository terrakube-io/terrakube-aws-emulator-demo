output "bucket_id" {
  description = "Created S3 bucket name."
  value       = module.drift_bucket.bucket_id
}

output "bucket_arn" {
  description = "Created S3 bucket ARN."
  value       = module.drift_bucket.bucket_arn
}
