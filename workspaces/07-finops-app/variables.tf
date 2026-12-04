variable "aws_region" {
  description = "AWS region targeted by the workspace."
  type        = string
  default     = "us-east-1"
}

variable "network_name_prefix" {
  description = "Prefix used by 01-platform-network to tag the shared VPC."
  type        = string
  default     = "demo-platform"
}

variable "name_prefix" {
  description = "Unique name prefix for FinOps compute resources."
  type        = string
  default     = "demo-finops"
}

variable "bucket_name" {
  description = "Unique S3 bucket name for FinOps artifacts."
  type        = string
  default     = "simple-aws-emulator-finops-artifacts"
}

variable "instance_type" {
  description = "EC2 instance type evaluated by Infracost."
  type        = string
  default     = "t3.medium"
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner tag for FinOps attribution."
  type        = string
  default     = "finops-team"
}
