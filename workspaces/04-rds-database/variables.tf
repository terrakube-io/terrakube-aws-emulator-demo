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
  description = "Unique name prefix for RDS resources."
  type        = string
  default     = "demo-data"
}

variable "instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"
}

variable "storage_encrypted" {
  description = "Enable RDS storage encryption."
  type        = bool
  default     = true
}

variable "publicly_accessible" {
  description = "Whether the RDS instance is publicly accessible."
  type        = bool
  default     = false
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner tag for governance tracking."
  type        = string
  default     = "data-team"
}
