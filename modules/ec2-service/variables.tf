variable "name_prefix" {
  description = "Prefix applied to EC2 service resources."
  type        = string
}

variable "vpc_id" {
  description = "Target VPC ID."
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID where the EC2 instance is launched."
  type        = string
}

variable "ami_id" {
  description = "AMI ID for the EC2 instance."
  type        = string
  default     = "ami-0c55b159cbfafe1f0"
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
  default     = "t3.micro"
}

variable "enable_imdsv2" {
  description = "Enforce IMDSv2 (http_tokens = required) on the EC2 instance."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to all EC2 service resources."
  type        = map(string)
  default     = {}
}
