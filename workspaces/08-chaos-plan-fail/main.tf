# Intentional plan-time failure: data source queries a VPC that does not exist.
data "aws_vpc" "missing" {
  filter {
    name   = "tag:Name"
    values = [var.missing_vpc_name]
  }
}

output "missing_vpc_id" {
  value = data.aws_vpc.missing.id
}
