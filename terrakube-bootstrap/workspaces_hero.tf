locals {
  hero_workspaces = {
    "01-platform-network" = {
      project     = "platform-foundation"
      folder      = "/workspaces/01-platform-network"
      template    = "plan_apply"
      description = "Upstream foundation VPC network (triggers downstream app and EKS workspaces)"
    }
    "02-platform-storage" = {
      project     = "platform-data"
      folder      = "/workspaces/02-platform-storage"
      template    = "plan_apply"
      description = "S3 storage workspace consuming s3-bucket module from Terrakube Registry"
    }
    "03-app-workload" = {
      project     = "app-services"
      folder      = "/workspaces/03-app-workload"
      template    = "plan_apply"
      description = "Downstream application EC2 + ALB workspace triggered by 01-platform-network"
    }
    "04-platform-rds" = {
      project     = "platform-data"
      folder      = "/workspaces/04-rds-database"
      template    = "plan_apply"
      description = "Encrypted private PostgreSQL RDS workspace protected by hard_mandatory OPA guardrails"
    }
    "05-eks-core-cluster" = {
      project     = "eks-platform"
      folder      = "/workspaces/05-eks-cluster"
      template    = "plan_approval_apply"
      description = "Managed EKS cluster guarded by SECOPS_APPROVERS manual approval gate"
    }
    "06-app-ec2-service" = {
      project     = "app-services"
      folder      = "/workspaces/06-ec2-fleet"
      template    = "plan_apply"
      description = "Standalone EC2 service triggered by 01-platform-network"
    }
    "07-finops-cost-demo" = {
      project     = "finops-workloads"
      folder      = "/workspaces/07-finops-app"
      template    = "plan_infracost_apply"
      description = "FinOps compute + S3 workload using Infracost template (dummy INFRACOST_KEY)"
    }
    "08-chaos-plan-fail" = {
      project     = "sandbox-chaos"
      folder      = "/workspaces/08-chaos-plan-fail"
      template    = "plan_apply"
      description = "Intentional plan-time failure (missing VPC data source)"
    }
    "09-chaos-apply-fail" = {
      project     = "sandbox-chaos"
      folder      = "/workspaces/09-chaos-apply-fail"
      template    = "plan_apply"
      description = "Intentional apply-time AWS Emulator failure (public ALB without IGW)"
    }
    "10-chaos-opa-hard-fail" = {
      project     = "sandbox-chaos"
      folder      = "/workspaces/10-chaos-opa-hard-fail"
      template    = "plan_apply"
      description = "Intentional OPA hard_mandatory block (S3 public access block disabled)"
    }
    "11-chaos-approval-gate" = {
      project     = "sandbox-chaos"
      folder      = "/workspaces/06-ec2-fleet"
      template    = "plan_approval_apply"
      description = "Sandbox compute deployment requiring SECOPS_APPROVERS approval gate"
    }
  }

  template_ids = {
    plan_apply           = terrakube_organization_template.plan_apply.id
    plan_approval_apply  = terrakube_organization_template.plan_approval_apply.id
    plan_infracost_apply = terrakube_organization_template.plan_infracost_apply.id
    destroy              = terrakube_organization_template.destroy.id
  }
}

resource "terrakube_workspace_vcs" "hero" {
  for_each = local.hero_workspaces

  organization_id = terrakube_organization.demo.id
  project_id      = terrakube_project.this[each.value.project].id
  name            = each.key
  description     = each.value.description
  execution_mode  = "remote"
  repository      = var.demo_repository_url
  branch          = "main"
  folder          = each.value.folder
  template_id     = local.template_ids[each.value.template]
  iac_type        = "terraform"
  iac_version     = var.terraform_version

  depends_on = [terrakube_team.admin]
}

resource "terrakube_workspace_variable" "chaos_approval_prefix" {
  organization_id = terrakube_organization.demo.id
  workspace_id    = terrakube_workspace_vcs.hero["11-chaos-approval-gate"].id
  key             = "name_prefix"
  value           = "chaos-approved-svc"
  description     = "Unique prefix for 11-chaos-approval-gate"
  category        = "TERRAFORM"
  sensitive       = false
  hcl             = false
}

# Run Triggers from 01-platform-network
resource "terrakube_workspace_run_trigger" "network_to_app_workload" {
  source_workspace_id      = terrakube_workspace_vcs.hero["01-platform-network"].id
  destination_workspace_id = terrakube_workspace_vcs.hero["03-app-workload"].id
  template_id              = terrakube_organization_template.plan_apply.id
  enabled                  = true
}

resource "terrakube_workspace_run_trigger" "network_to_ec2_service" {
  source_workspace_id      = terrakube_workspace_vcs.hero["01-platform-network"].id
  destination_workspace_id = terrakube_workspace_vcs.hero["06-app-ec2-service"].id
  template_id              = terrakube_organization_template.plan_apply.id
  enabled                  = true
}

resource "terrakube_workspace_run_trigger" "network_to_eks" {
  source_workspace_id      = terrakube_workspace_vcs.hero["01-platform-network"].id
  destination_workspace_id = terrakube_workspace_vcs.hero["05-eks-core-cluster"].id
  template_id              = terrakube_organization_template.plan_approval_apply.id
  enabled                  = true
}
