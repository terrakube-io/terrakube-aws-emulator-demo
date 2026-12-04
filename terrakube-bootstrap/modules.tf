locals {
  registry_modules = {
    "network"      = "AWS VPC, Internet Gateway, public subnets, and web security group"
    "s3-bucket"    = "Encrypted, versioned S3 bucket with public access block"
    "app-compute"  = "EC2 instance (IMDSv2) with Application Load Balancer"
    "rds-database" = "Encrypted private PostgreSQL RDS instance and DB subnet group"
    "eks-cluster"  = "Managed EKS cluster, IAM roles, and managed node group"
    "ec2-service"  = "Standalone EC2 compute service with security group and IMDSv2"
  }
}

resource "terrakube_module" "this" {
  for_each = local.registry_modules

  name            = each.key
  organization_id = terrakube_organization.demo.id
  description     = each.value
  provider_name   = "aws"
  source          = var.demo_repository_url
  folder          = "/modules/${each.key}/"
  tag_prefix      = "${each.key}/"

  depends_on = [terrakube_team.admin]
}
