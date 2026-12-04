locals {
  fleet_indices = range(1, var.fleet_workspaces_per_project + 1)

  chaos_folders = [
    "/workspaces/08-chaos-plan-fail",
    "/workspaces/09-chaos-apply-fail",
    "/workspaces/10-chaos-opa-hard-fail",
    "/workspaces/06-ec2-fleet",
  ]

  fleet_platform_foundation = {
    for i in local.fleet_indices : format("fleet-net-%04d", i) => {
      project     = "platform-foundation"
      folder      = "/workspaces/01-platform-network"
      template    = "plan_apply"
      description = "Generated fleet foundation workspace #${i}"
      tf_vars = {
        name_prefix = format("fleet-net-%04d", i)
        owner       = "platform-team"
      }
      env_vars = {
        APP_ID        = format("net-%04d", i)
        SERVICE_OWNER = "platform-engineers"
      }
    }
  }

  fleet_platform_data = {
    for i in local.fleet_indices : format("fleet-data-%04d", i) => {
      project     = "platform-data"
      folder      = i % 2 == 0 ? "/workspaces/04-rds-database" : "/workspaces/02-platform-storage"
      template    = "plan_apply"
      description = "Generated fleet data workspace #${i}"
      tf_vars = i % 2 == 0 ? {
        name_prefix = format("fleet-rds-%04d", i)
        owner       = "data-team"
        } : {
        bucket_name = format("simple-aws-emu-fleet-%04d", i)
        owner       = "data-team"
      }
      env_vars = {
        APP_ID        = format("data-%04d", i)
        SERVICE_OWNER = "data-platform"
      }
    }
  }

  fleet_app_services = {
    for i in local.fleet_indices : format("fleet-app-%04d", i) => {
      project     = "app-services"
      folder      = "/workspaces/06-ec2-fleet"
      template    = "plan_apply"
      description = "Generated fleet application service workspace #${i}"
      tf_vars = {
        name_prefix = format("fleet-app-%04d", i)
        owner       = "app-team"
      }
      env_vars = {
        APP_ID        = format("app-%04d", i)
        SERVICE_OWNER = "aws-developers"
      }
    }
  }

  fleet_eks_platform = {
    for i in local.fleet_indices : format("fleet-eks-%04d", i) => {
      project     = "eks-platform"
      folder      = "/workspaces/05-eks-cluster"
      template    = "plan_approval_apply"
      description = "Generated fleet EKS cluster workspace #${i} (approval gated)"
      tf_vars = {
        cluster_name = format("fleet-eks-%04d", i)
        owner        = "platform-team"
      }
      env_vars = {
        APP_ID        = format("eks-%04d", i)
        SERVICE_OWNER = "platform-engineers"
      }
    }
  }

  fleet_finops_workloads = {
    for i in local.fleet_indices : format("fleet-finops-%04d", i) => {
      project     = "finops-workloads"
      folder      = "/workspaces/07-finops-app"
      template    = "plan_apply"
      description = "Generated fleet FinOps workspace #${i} (native Infracost via INFRACOST_API_KEY)"
      tf_vars = {
        name_prefix = format("fleet-finops-%04d", i)
        bucket_name = format("simple-aws-emu-finops-%04d", i)
        owner       = "finops-team"
      }
      env_vars = {
        APP_ID        = format("finops-%04d", i)
        SERVICE_OWNER = "finops-team"
      }
    }
  }

  fleet_sandbox_chaos = {
    for i in local.fleet_indices : format("fleet-chaos-%04d", i) => {
      project     = "sandbox-chaos"
      folder      = local.chaos_folders[(i - 1) % 4]
      template    = (i % 4 == 0) ? "plan_approval_apply" : "plan_apply"
      description = "Generated fleet chaos workspace #${i}"
      tf_vars = (
        (i - 1) % 4 == 0 ? {
          missing_vpc_name = format("missing-vpc-chaos-%04d", i)
          } : (i - 1) % 4 == 2 ? {
          bucket_name = format("chaos-public-bucket-%04d", i)
          owner       = "chaos-team"
          } : {
          name_prefix = format("fleet-chaos-%04d", i)
          owner       = "chaos-team"
        }
      )
      env_vars = {
        APP_ID        = format("chaos-%04d", i)
        SERVICE_OWNER = "sandbox-chaos"
      }
    }
  }

  fleet_workspaces = merge(
    local.fleet_platform_foundation,
    local.fleet_platform_data,
    local.fleet_app_services,
    local.fleet_eks_platform,
    local.fleet_finops_workloads,
    local.fleet_sandbox_chaos,
  )

  fleet_workspace_vars = merge([
    for ws_key, ws in local.fleet_workspaces : merge(
      {
        for k, v in ws.tf_vars : "${ws_key}:tf:${k}" => {
          ws_key   = ws_key
          key      = k
          value    = v
          category = "TERRAFORM"
        }
      },
      {
        for k, v in ws.env_vars : "${ws_key}:env:${k}" => {
          ws_key   = ws_key
          key      = k
          value    = v
          category = "ENV"
        }
      }
    )
  ]...)
}

resource "terrakube_workspace_vcs" "fleet" {
  for_each = local.fleet_workspaces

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

resource "terrakube_workspace_variable" "fleet" {
  for_each = local.fleet_workspace_vars

  organization_id = terrakube_organization.demo.id
  workspace_id    = terrakube_workspace_vcs.fleet[each.value.ws_key].id
  key             = each.value.key
  value           = each.value.value
  description     = "Fleet workspace variable (${each.value.key})"
  category        = each.value.category
  sensitive       = false
  hcl             = false
}
