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

module "compute" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/ec2-service/aws"
  version = "1.0.0"

  name_prefix   = var.name_prefix
  vpc_id        = data.aws_vpc.platform.id
  subnet_id     = sort(data.aws_subnets.platform.ids)[0]
  instance_type = var.instance_type

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
  }
}

module "artifacts" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/s3-bucket/aws"
  version = "1.0.0"

  bucket_name = var.bucket_name

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
  }
}
