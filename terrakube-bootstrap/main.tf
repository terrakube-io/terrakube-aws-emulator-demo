resource "terrakube_organization" "demo" {
  name           = var.organization_name
  description    = "End-to-end AWS Emulator enterprise demo organization"
  execution_mode = "remote"
}

resource "terrakube_organization_variable" "aws_endpoint_url" {
  organization_id = terrakube_organization.demo.id
  key             = "AWS_ENDPOINT_URL"
  value           = var.aws_emulator_endpoint
  description     = "Routes Terraform AWS provider calls to the local AWS Emulator"
  category        = "ENV"
  sensitive       = false
  hcl             = false

  depends_on = [terrakube_team.admin]
}

resource "terrakube_organization_variable" "aws_access_key_id" {
  organization_id = terrakube_organization.demo.id
  key             = "AWS_ACCESS_KEY_ID"
  value           = "test"
  description     = "Static dummy AWS access key for AWS Emulator (--auth off)"
  category        = "ENV"
  sensitive       = false
  hcl             = false

  depends_on = [terrakube_team.admin]
}

resource "terrakube_organization_variable" "aws_secret_access_key" {
  organization_id = terrakube_organization.demo.id
  key             = "AWS_SECRET_ACCESS_KEY"
  value           = "test"
  description     = "Static dummy AWS secret key for AWS Emulator (--auth off)"
  category        = "ENV"
  sensitive       = true
  hcl             = false

  depends_on = [terrakube_team.admin]
}

resource "terrakube_organization_variable" "aws_default_region" {
  organization_id = terrakube_organization.demo.id
  key             = "AWS_DEFAULT_REGION"
  value           = "us-east-1"
  description     = "Default AWS region for emulated deployments"
  category        = "ENV"
  sensitive       = false
  hcl             = false

  depends_on = [terrakube_team.admin]
}

# 7 Domain Projects
locals {
  projects = {
    "platform-foundation" = "Core VPC networking and security foundation"
    "platform-data"       = "Shared S3 storage and RDS databases with hard OPA guardrails"
    "app-services"        = "Application EC2 and ALB services triggered by foundation updates"
    "eks-platform"        = "Managed EKS clusters protected by OPA and SecOps approval gates"
    "finops-workloads"    = "Cost-monitored workloads using the Infracost workflow template"
    "sandbox-chaos"       = "Intentional failure scenarios (plan, apply, OPA) and approval gates"
    "drift-detection"     = "End-to-end drift detection scenarios (manual, auto-remediate, scheduled, auto-pause)"
  }
}

resource "terrakube_project" "this" {
  for_each = local.projects

  name            = each.key
  organization_id = terrakube_organization.demo.id
  description     = each.value

  depends_on = [terrakube_team.admin]
}
