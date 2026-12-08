module "drift_bucket" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/s3-bucket/aws"
  version = "1.0.0"

  bucket_name         = var.bucket_name
  enable_versioning   = var.enable_versioning
  block_public_access = var.block_public_access
  force_destroy       = true

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
    DriftTest   = "true"
  }
}
