module "insecure_bucket" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/s3-bucket/aws"
  version = "1.0.0"

  bucket_name         = var.bucket_name
  block_public_access = var.block_public_access

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
  }
}
