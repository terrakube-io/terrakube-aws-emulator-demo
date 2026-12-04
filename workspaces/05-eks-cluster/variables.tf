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

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
  default     = "demo-eks-core"
}

variable "desired_size" {
  description = "Desired number of EKS worker nodes."
  type        = number
  default     = 1
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner tag for governance tracking."
  type        = string
  default     = "platform-team"
}
