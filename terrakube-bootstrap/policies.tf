resource "terrakube_policy_set" "required_tags" {
  organization_id   = terrakube_organization.demo.id
  name              = "aws-required-tags"
  description       = "Requires non-empty Environment and Owner tags on AWS resources"
  enforcement_level = "soft_mandatory"
  override_team     = terrakube_team.secops.name
  global            = true
  repository        = var.demo_repository_url
  branch            = "main"
  folder            = "policies/required-tags"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_policy_set" "security_guardrails" {
  organization_id   = terrakube_organization.demo.id
  name              = "aws-security-guardrails"
  description       = "Enforces S3 public access block, EC2 IMDSv2, approved instance types, and private encrypted RDS"
  enforcement_level = "hard_mandatory"
  global            = false
  repository        = var.demo_repository_url
  branch            = "main"
  folder            = "policies/security-guardrails"

  depends_on = [terrakube_team.admin]
}

locals {
  hard_policy_projects = toset([
    "platform-data",
    "app-services",
    "eks-platform",
    "sandbox-chaos",
    "drift-detection",
  ])
}

resource "terrakube_policy_attachment" "security_projects" {
  for_each = local.hard_policy_projects

  policy_set_id = terrakube_policy_set.security_guardrails.id
  project_id    = terrakube_project.this[each.key].id
}
