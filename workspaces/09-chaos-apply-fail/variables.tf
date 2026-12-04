variable "aws_region" {
  description = "AWS region targeted by the workspace."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Unique name prefix for the intentionally failing ALB stack."
  type        = string
  default     = "chaos-no-igw"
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
