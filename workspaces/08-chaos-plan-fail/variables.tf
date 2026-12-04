variable "aws_region" {
  description = "AWS region targeted by the workspace."
  type        = string
  default     = "us-east-1"
}

variable "missing_vpc_name" {
  description = "Intentionally non-existent VPC Name tag so terraform plan fails."
  type        = string
  default     = "non-existent-vpc-plan-fail"
}
