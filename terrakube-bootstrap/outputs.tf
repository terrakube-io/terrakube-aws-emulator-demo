output "organization_id" {
  description = "Created Terrakube organization ID."
  value       = terrakube_organization.demo.id
}

output "project_ids" {
  description = "Created Terrakube project IDs."
  value       = { for k, p in terrakube_project.this : k => p.id }
}

output "module_ids" {
  description = "Created Terrakube Registry module IDs."
  value       = { for k, m in terrakube_module.this : k => m.id }
}

output "collection_ids" {
  description = "Created Terrakube Variable Collection IDs."
  value       = { for k, c in terrakube_collection.this : k => c.id }
}

output "policy_set_ids" {
  description = "Created OPA Policy Set IDs."
  value = {
    required_tags       = terrakube_policy_set.required_tags.id
    security_guardrails = terrakube_policy_set.security_guardrails.id
  }
}

output "hero_workspace_ids" {
  description = "Created hero workspace IDs."
  value       = { for k, w in terrakube_workspace_vcs.hero : k => w.id }
}

output "fleet_workspace_count" {
  description = "Number of generated fleet workspaces."
  value       = length(terrakube_workspace_vcs.fleet)
}

output "total_workspace_count" {
  description = "Total number of workspaces provisioned (hero + fleet)."
  value       = length(terrakube_workspace_vcs.hero) + length(terrakube_workspace_vcs.fleet)
}
