variable "aws_region" {
  description = "AWS region targeted by the workspace."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket."
  type        = string
  default     = "terrakube-drift-demo-bucket"
}

variable "enable_versioning" {
  description = "Enable S3 bucket versioning."
  type        = bool
  default     = true
}

variable "block_public_access" {
  description = "Block all public access to the S3 bucket."
  type        = bool
  default     = true
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner tag for cost/governance tracking."
  type        = string
  default     = "platform-team"
}
