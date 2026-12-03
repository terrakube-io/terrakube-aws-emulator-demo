variable "aws_region" {
  description = "AWS region targeted by the workspace."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Name prefix for platform network resources."
  type        = string
  default     = "demo-platform"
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
