output "organization_id" {
  description = "Created Terrakube organization ID."
  value       = terrakube_organization.demo.id
}

output "project_ids" {
  description = "Created Terrakube project IDs."
  value = {
    platform_foundation = terrakube_project.platform_foundation.id
    platform_data       = terrakube_project.platform_data.id
    app_services        = terrakube_project.app_services.id
  }
}

output "workspace_ids" {
  description = "Created Terrakube workspace IDs."
  value = {
    platform_network = terrakube_workspace_vcs.platform_network.id
    platform_storage = terrakube_workspace_vcs.platform_storage.id
    app_workload     = terrakube_workspace_vcs.app_workload.id
  }
}

output "module_ids" {
  description = "Created Terrakube Registry module IDs."
  value = {
    network     = terrakube_module.network.id
    s3_bucket   = terrakube_module.s3_bucket.id
    app_compute = terrakube_module.app_compute.id
  }
}

output "policy_set_ids" {
  description = "Created OPA Policy Set IDs."
  value = {
    required_tags       = terrakube_policy_set.required_tags.id
    security_guardrails = terrakube_policy_set.security_guardrails.id
  }
}
