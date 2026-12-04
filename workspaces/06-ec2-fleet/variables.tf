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
  description = "Unique name prefix for the EC2 service."
  type        = string
  default     = "demo-svc"
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
  default     = "t3.micro"
}

variable "enable_imdsv2" {
  description = "Enforce IMDSv2 on the EC2 instance."
  type        = bool
  default     = true
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner tag for governance tracking."
  type        = string
  default     = "app-team"
}
