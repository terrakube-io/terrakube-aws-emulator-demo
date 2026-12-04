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

module "eks_cluster" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/eks-cluster/aws"
  version = "1.0.0"

  cluster_name = var.cluster_name
  subnet_ids   = sort(data.aws_subnets.platform.ids)
  desired_size = var.desired_size

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
  }
}
