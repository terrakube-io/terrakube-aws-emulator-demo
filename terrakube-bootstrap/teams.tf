resource "terrakube_team" "admin" {
  name            = "TERRAKUBE_ADMIN"
  organization_id = terrakube_organization.demo.id
  role            = "admin"
}

resource "terrakube_team" "platform" {
  name            = "PLATFORM_ENGINEERS"
  organization_id = terrakube_organization.demo.id
  role            = "read"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_team" "aws_devs" {
  name            = "AWS_DEVELOPERS"
  organization_id = terrakube_organization.demo.id
  role            = "read"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_team" "finops" {
  name            = "FINOPS_TEAM"
  organization_id = terrakube_organization.demo.id
  role            = "read"

  depends_on = [terrakube_team.admin]
}

resource "terrakube_team" "secops" {
  name              = "SECOPS_APPROVERS"
  organization_id   = terrakube_organization.demo.id
  role              = "custom"
  approve_job       = true
  plan_job          = false
  manage_job        = false
  manage_workspace  = false
  manage_state      = false
  manage_policies   = true
  manage_module     = false
  manage_provider   = false
  manage_vcs        = false
  manage_template   = false
  manage_collection = false

  depends_on = [terrakube_team.admin]
}

resource "terrakube_team" "viewers" {
  name            = "AUDIT_VIEWERS"
  organization_id = terrakube_organization.demo.id
  role            = "read"

  depends_on = [terrakube_team.admin]
}

locals {
  project_access_matrix = {
    # PLATFORM_ENGINEERS
    "platform:platform-foundation" = { team = terrakube_team.platform.name, project = "platform-foundation", role = "write" }
    "platform:platform-data"       = { team = terrakube_team.platform.name, project = "platform-data", role = "write" }
    "platform:eks-platform"        = { team = terrakube_team.platform.name, project = "eks-platform", role = "write" }
    "platform:drift-detection"     = { team = terrakube_team.platform.name, project = "drift-detection", role = "write" }
    "platform:app-services"        = { team = terrakube_team.platform.name, project = "app-services", role = "read" }
    "platform:finops-workloads"    = { team = terrakube_team.platform.name, project = "finops-workloads", role = "read" }
    "platform:sandbox-chaos"       = { team = terrakube_team.platform.name, project = "sandbox-chaos", role = "read" }

    # AWS_DEVELOPERS
    "aws_devs:platform-foundation" = { team = terrakube_team.aws_devs.name, project = "platform-foundation", role = "read" }
    "aws_devs:app-services"        = { team = terrakube_team.aws_devs.name, project = "app-services", role = "write" }
    "aws_devs:sandbox-chaos"       = { team = terrakube_team.aws_devs.name, project = "sandbox-chaos", role = "write" }
    "aws_devs:drift-detection"     = { team = terrakube_team.aws_devs.name, project = "drift-detection", role = "write" }

    # FINOPS_TEAM
    "finops:finops-workloads" = { team = terrakube_team.finops.name, project = "finops-workloads", role = "write" }
    "finops:app-services"     = { team = terrakube_team.finops.name, project = "app-services", role = "plan" }

    # AUDIT_VIEWERS
    "viewers:platform-foundation" = { team = terrakube_team.viewers.name, project = "platform-foundation", role = "read" }
    "viewers:platform-data"       = { team = terrakube_team.viewers.name, project = "platform-data", role = "read" }
    "viewers:drift-detection"     = { team = terrakube_team.viewers.name, project = "drift-detection", role = "read" }
  }
}

resource "terrakube_project_access" "matrix" {
  for_each = local.project_access_matrix

  name            = each.value.team
  organization_id = terrakube_organization.demo.id
  project_id      = terrakube_project.this[each.value.project].id
  role            = each.value.role

  depends_on = [terrakube_team.admin]
}

resource "terrakube_project_access" "secops_approvals" {
  for_each = terrakube_project.this

  name             = terrakube_team.secops.name
  organization_id  = terrakube_organization.demo.id
  project_id       = each.value.id
  role             = "custom"
  approve_job      = true
  plan_job         = false
  manage_job       = false
  manage_workspace = false
  manage_state     = false

  depends_on = [terrakube_team.admin]
}
