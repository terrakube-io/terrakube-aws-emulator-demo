variable "aws_region" {
  description = "AWS region targeted by the workspace."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "S3 bucket name for the intentional OPA hard_mandatory violation."
  type        = string
  default     = "chaos-insecure-public-bucket"
}

variable "block_public_access" {
  description = "Intentionally set to false so aws-security-guardrails blocks apply."
  type        = bool
  default     = false
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "sandbox"
}

variable "owner" {
  description = "Owner tag for governance tracking."
  type        = string
  default     = "chaos-team"
}
