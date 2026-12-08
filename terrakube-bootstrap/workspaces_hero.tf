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
      template    = "plan_apply"
      description = "FinOps compute + S3 workload using native Infracost via INFRACOST_API_KEY"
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
    "12-drift-manual-remediate" = {
      project     = "drift-detection"
      folder      = "/workspaces/11-drift-s3-app"
      template    = "plan_apply"
      description = "Detect-only drift scenario (+1 ~2 -0) with manual UI remediation"
    }
    "13-drift-auto-remediate" = {
      project     = "drift-detection"
      folder      = "/workspaces/11-drift-s3-app"
      template    = "plan_apply"
      description = "Opt-in auto-remediation drift scenario (driftAutoRemediate = true)"
    }
    "14-drift-scheduled-custom" = {
      project     = "drift-detection"
      folder      = "/workspaces/11-drift-s3-app"
      template    = "plan_approval_apply"
      description = "Custom cron & timezone drift scenario gated by SECOPS_APPROVERS approval"
    }
    "15-drift-auto-pause-error" = {
      project     = "drift-detection"
      folder      = "/workspaces/08-chaos-plan-fail"
      template    = "plan_apply"
      description = "Consecutive failure drift scenario to verify driftAutoPaused and UI Resume"
    }
  }

  drift_workspace_vars = {
    "12-drift-manual-remediate:bucket_name" = {
      workspace = "12-drift-manual-remediate"
      key       = "bucket_name"
      value     = "terrakube-drift-manual-demo"
      desc      = "Unique S3 bucket name for 12-drift-manual-remediate"
    }
    "13-drift-auto-remediate:bucket_name" = {
      workspace = "13-drift-auto-remediate"
      key       = "bucket_name"
      value     = "terrakube-drift-auto-demo"
      desc      = "Unique S3 bucket name for 13-drift-auto-remediate"
    }
    "14-drift-scheduled-custom:bucket_name" = {
      workspace = "14-drift-scheduled-custom"
      key       = "bucket_name"
      value     = "terrakube-drift-scheduled-demo"
      desc      = "Unique S3 bucket name for 14-drift-scheduled-custom"
    }
    "15-drift-auto-pause-error:missing_vpc_name" = {
      workspace = "15-drift-auto-pause-error"
      key       = "missing_vpc_name"
      value     = "drift-missing-vpc"
      desc      = "Non-existent VPC name to trigger deterministic plan failures"
    }
  }

  template_ids = {
    plan_apply          = terrakube_organization_template.plan_apply.id
    plan_approval_apply = terrakube_organization_template.plan_approval_apply.id
    destroy             = terrakube_organization_template.destroy.id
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
  branch          = var.demo_repository_branch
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

resource "terrakube_workspace_variable" "drift_workspace_vars" {
  for_each = local.drift_workspace_vars

  organization_id = terrakube_organization.demo.id
  workspace_id    = terrakube_workspace_vcs.hero[each.value.workspace].id
  key             = each.value.key
  value           = each.value.value
  description     = each.value.desc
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
