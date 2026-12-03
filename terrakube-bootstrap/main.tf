resource "terrakube_organization" "demo" {
  name           = var.organization_name
  description    = "End-to-end AWS Emulator demo organization"
  execution_mode = "remote"
}

resource "terrakube_team" "admin" {
  name            = "TERRAKUBE_ADMIN"
  organization_id = terrakube_organization.demo.id
  role            = "admin"
}

resource "terrakube_organization_template" "plan_apply" {
  name            = "Plan and Apply"
  organization_id = terrakube_organization.demo.id
  description     = "Runs Terraform Plan (including OPA evaluation) followed by Terraform Apply"
  version         = "1.0.0"
  content         = <<-EOF
    flow:
      - type: "terraformPlan"
        name: "Plan"
        step: 100
      - type: "terraformApply"
        name: "Apply"
        step: 200
  EOF

  depends_on = [terrakube_team.admin]
}

resource "terrakube_organization_template" "destroy" {
  name            = "Destroy"
  organization_id = terrakube_organization.demo.id
  description     = "Destroys workspace resources"
  version         = "1.0.0"
  content         = <<-EOF
    flow:
      - type: "terraformDestroy"
        name: "Destroy"
        step: 100
  EOF

  depends_on = [terrakube_team.admin]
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

# Projects
resource "terrakube_project" "platform_foundation" {
  name            = "platform-foundation"
  organization_id = terrakube_organization.demo.id
  description     = "Core VPC networking and security foundation"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_project" "platform_data" {
  name            = "platform-data"
  organization_id = terrakube_organization.demo.id
  description     = "Shared storage and data resources"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_project" "app_services" {
  name            = "app-services"
  organization_id = terrakube_organization.demo.id
  description     = "Application compute and load balancers"

  depends_on = [terrakube_team.admin]
}

# Private Terrakube Registry Modules
resource "terrakube_module" "network" {
  name            = "network"
  organization_id = terrakube_organization.demo.id
  description     = "AWS VPC, Internet Gateway, public subnets, and web security group"
  provider_name   = "aws"
  source          = var.demo_repository_url
  folder          = "/modules/network/"
  tag_prefix      = "network/"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_module" "s3_bucket" {
  name            = "s3-bucket"
  organization_id = terrakube_organization.demo.id
  description     = "Encrypted, versioned S3 bucket with public access block"
  provider_name   = "aws"
  source          = var.demo_repository_url
  folder          = "/modules/s3-bucket/"
  tag_prefix      = "s3-bucket/"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_module" "app_compute" {
  name            = "app-compute"
  organization_id = terrakube_organization.demo.id
  description     = "EC2 instance (IMDSv2) with Application Load Balancer"
  provider_name   = "aws"
  source          = var.demo_repository_url
  folder          = "/modules/app-compute/"
  tag_prefix      = "app-compute/"

  depends_on = [terrakube_team.admin]
}

# Workspaces
resource "terrakube_workspace_vcs" "platform_network" {
  organization_id = terrakube_organization.demo.id
  project_id      = terrakube_project.platform_foundation.id
  name            = "01-platform-network"
  description     = "Upstream foundation VPC network (triggers 03-app-workload on state change)"
  execution_mode  = "remote"
  repository      = var.demo_repository_url
  branch          = "main"
  folder          = "/workspaces/01-platform-network"
  template_id     = terrakube_organization_template.plan_apply.id
  iac_type        = "terraform"
  iac_version     = var.terraform_version
}

resource "terrakube_workspace_vcs" "platform_storage" {
  organization_id = terrakube_organization.demo.id
  project_id      = terrakube_project.platform_data.id
  name            = "02-platform-storage"
  description     = "S3 storage workspace consuming s3-bucket module from Terrakube Registry"
  execution_mode  = "remote"
  repository      = var.demo_repository_url
  branch          = "main"
  folder          = "/workspaces/02-platform-storage"
  template_id     = terrakube_organization_template.plan_apply.id
  iac_type        = "terraform"
  iac_version     = var.terraform_version
}

resource "terrakube_workspace_vcs" "app_workload" {
  organization_id = terrakube_organization.demo.id
  project_id      = terrakube_project.app_services.id
  name            = "03-app-workload"
  description     = "Downstream application EC2 + ALB workspace triggered by 01-platform-network"
  execution_mode  = "remote"
  repository      = var.demo_repository_url
  branch          = "main"
  folder          = "/workspaces/03-app-workload"
  template_id     = terrakube_organization_template.plan_apply.id
  iac_type        = "terraform"
  iac_version     = var.terraform_version
}

# Workspace Run Trigger: 01-platform-network -> 03-app-workload
resource "terrakube_workspace_run_trigger" "network_to_app" {
  source_workspace_id      = terrakube_workspace_vcs.platform_network.id
  destination_workspace_id = terrakube_workspace_vcs.app_workload.id
  template_id              = terrakube_organization_template.plan_apply.id
  enabled                  = true
}

# OPA Policy Sets & Attachments
resource "terrakube_policy_set" "required_tags" {
  organization_id   = terrakube_organization.demo.id
  name              = "aws-required-tags"
  description       = "Requires non-empty Environment and Owner tags on AWS resources"
  enforcement_level = "soft_mandatory"
  override_team     = terrakube_team.admin.name
  global            = true
  repository        = var.demo_repository_url
  branch            = "main"
  folder            = "policies/required-tags"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_policy_set" "security_guardrails" {
  organization_id   = terrakube_organization.demo.id
  name              = "aws-security-guardrails"
  description       = "Enforces S3 public access block, EC2 IMDSv2, and approved instance types"
  enforcement_level = "hard_mandatory"
  global            = false
  repository        = var.demo_repository_url
  branch            = "main"
  folder            = "policies/security-guardrails"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_policy_attachment" "security_platform_data" {
  policy_set_id = terrakube_policy_set.security_guardrails.id
  project_id    = terrakube_project.platform_data.id
}

resource "terrakube_policy_attachment" "security_app_services" {
  policy_set_id = terrakube_policy_set.security_guardrails.id
  project_id    = terrakube_project.app_services.id
}
