variable "name_prefix" {
  description = "Prefix applied to RDS resources."
  type        = string
}

variable "vpc_id" {
  description = "Target VPC ID."
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for the DB subnet group."
  type        = list(string)
}

variable "engine" {
  description = "RDS database engine."
  type        = string
  default     = "postgres"
}

variable "engine_version" {
  description = "RDS database engine version."
  type        = string
  default     = "16"
}

variable "instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  description = "Allocated storage in GiB."
  type        = number
  default     = 20
}

variable "username" {
  description = "Master database username."
  type        = string
  default     = "demo_admin"
}

variable "password" {
  description = "Master database password."
  type        = string
  default     = "DemoPassword123!"
  sensitive   = true
}

variable "storage_encrypted" {
  description = "Enable storage encryption at rest."
  type        = bool
  default     = true
}

variable "publicly_accessible" {
  description = "Whether the RDS instance is publicly accessible."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to all RDS resources."
  type        = map(string)
  default     = {}
}
