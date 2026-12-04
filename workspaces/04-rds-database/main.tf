data "aws_vpc" "platform" {
  filter {
    name   = "tag:Name"
    values = ["${var.network_name_prefix}-vpc"]
  }
}

data "aws_subnets" "platform" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.platform.id]
  }
}

module "rds_database" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/rds-database/aws"
  version = "1.0.0"

  name_prefix         = var.name_prefix
  vpc_id              = data.aws_vpc.platform.id
  subnet_ids          = sort(data.aws_subnets.platform.ids)
  instance_class      = var.instance_class
  storage_encrypted   = var.storage_encrypted
  publicly_accessible = var.publicly_accessible

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
  }
}
