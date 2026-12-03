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

data "aws_security_group" "platform" {
  vpc_id = data.aws_vpc.platform.id
  name   = "${var.network_name_prefix}-web-sg"
}

module "app_compute" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/app-compute/aws"
  version = "1.0.0"

  name_prefix       = var.name_prefix
  vpc_id            = data.aws_vpc.platform.id
  subnet_ids        = sort(data.aws_subnets.platform.ids)
  security_group_id = data.aws_security_group.platform.id
  instance_type     = var.instance_type
  enable_imdsv2     = var.enable_imdsv2

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
  }
}
