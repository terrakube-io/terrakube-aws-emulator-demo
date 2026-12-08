locals {
  project_collections = {
    "platform-foundation" = {
      name        = "col-platform-foundation"
      priority    = 10
      description = "Shared foundation tags and cost metadata"
      items = [
        { key = "environment", value = "dev", category = "TERRAFORM", sensitive = false, desc = "Environment tag" },
        { key = "COST_CENTER", value = "CC-1000", category = "ENV", sensitive = false, desc = "Platform cost center" },
        { key = "PLATFORM_TIER", value = "core", category = "ENV", sensitive = false, desc = "Platform tier" },
      ]
    }
    "platform-data" = {
      name        = "col-platform-data"
      priority    = 20
      description = "Shared data classification and backup defaults"
      items = [
        { key = "environment", value = "dev", category = "TERRAFORM", sensitive = false, desc = "Environment tag" },
        { key = "DATA_CLASSIFICATION", value = "confidential", category = "ENV", sensitive = false, desc = "Data classification" },
        { key = "BACKUP_RETENTION_DAYS", value = "14", category = "ENV", sensitive = false, desc = "Backup retention policy" },
      ]
    }
    "app-services" = {
      name        = "col-app-services"
      priority    = 30
      description = "Shared application service runtime defaults"
      items = [
        { key = "environment", value = "dev", category = "TERRAFORM", sensitive = false, desc = "Environment tag" },
        { key = "SERVICE_TIER", value = "web", category = "ENV", sensitive = false, desc = "Service tier" },
        { key = "LOG_LEVEL", value = "info", category = "ENV", sensitive = false, desc = "Default log level" },
      ]
    }
    "eks-platform" = {
      name        = "col-eks-platform"
      priority    = 40
      description = "Shared Kubernetes platform configuration"
      items = [
        { key = "environment", value = "dev", category = "TERRAFORM", sensitive = false, desc = "Environment tag" },
        { key = "K8S_CLUSTER_TIER", value = "standard", category = "ENV", sensitive = false, desc = "EKS cluster tier" },
        { key = "ENABLE_AUDIT_LOGS", value = "true", category = "ENV", sensitive = false, desc = "Audit logging flag" },
      ]
    }
    "finops-workloads" = {
      name        = "col-finops-workloads"
      priority    = 50
      description = "FinOps native Infracost API key and budget metadata"
      items = [
        { key = "environment", value = "dev", category = "TERRAFORM", sensitive = false, desc = "Environment tag" },
        { key = "INFRACOST_API_KEY", value = var.infracost_api_key, category = "ENV", sensitive = true, desc = "Native Infracost API key (replace dummy placeholder to enable live cost breakdowns)" },
        { key = "COST_CENTER", value = "CC-FINOPS", category = "ENV", sensitive = false, desc = "FinOps cost center" },
        { key = "FINOPS_BUDGET_USD", value = "500", category = "ENV", sensitive = false, desc = "Monthly budget threshold" },
      ]
    }
    "sandbox-chaos" = {
      name        = "col-sandbox-chaos"
      priority    = 60
      description = "Sandbox chaos testing defaults"
      items = [
        { key = "environment", value = "sandbox", category = "TERRAFORM", sensitive = false, desc = "Sandbox environment tag" },
        { key = "CHAOS_MODE", value = "enabled", category = "ENV", sensitive = false, desc = "Chaos testing flag" },
      ]
    }
    "drift-detection" = {
      name        = "col-drift-detection"
      priority    = 70
      description = "Drift detection E2E scenario defaults"
      items = [
        { key = "environment", value = "dev", category = "TERRAFORM", sensitive = false, desc = "Environment tag" },
        { key = "DRIFT_SCENARIO", value = "aws-emulator", category = "ENV", sensitive = false, desc = "Drift detection E2E scenario marker" },
      ]
    }
  }

  collection_items = merge([
    for proj_key, col in local.project_collections : {
      for item in col.items : "${proj_key}:${item.key}" => {
        project_key = proj_key
        key         = item.key
        value       = item.value
        category    = item.category
        sensitive   = item.sensitive
        description = item.desc
      }
    }
  ]...)

  hero_collection_refs = {
    for k, ws in local.hero_workspaces : "hero:${k}" => {
      project_key  = ws.project
      workspace_id = terrakube_workspace_vcs.hero[k].id
    }
  }

  fleet_collection_refs = {
    for k, ws in local.fleet_workspaces : "fleet:${k}" => {
      project_key  = ws.project
      workspace_id = terrakube_workspace_vcs.fleet[k].id
    }
  }

  all_collection_refs = merge(local.hero_collection_refs, local.fleet_collection_refs)
}

resource "terrakube_collection" "this" {
  for_each = local.project_collections

  name            = each.value.name
  organization_id = terrakube_organization.demo.id
  priority        = each.value.priority
  description     = each.value.description

  depends_on = [terrakube_team.admin]
}

resource "terrakube_collection_item" "this" {
  for_each = local.collection_items

  organization_id = terrakube_organization.demo.id
  collection_id   = terrakube_collection.this[each.value.project_key].id
  key             = each.value.key
  value           = each.value.value
  description     = each.value.description
  category        = each.value.category
  sensitive       = each.value.sensitive
  hcl             = false
}

resource "terrakube_collection_reference" "this" {
  for_each = local.all_collection_refs

  organization_id = terrakube_organization.demo.id
  collection_id   = terrakube_collection.this[each.value.project_key].id
  workspace_id    = each.value.workspace_id
  description     = "Project collection binding (${each.value.project_key})"
}
