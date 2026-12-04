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

resource "terrakube_organization_template" "plan_approval_apply" {
  name            = "Plan, Approval and Apply"
  organization_id = terrakube_organization.demo.id
  description     = "Runs Terraform Plan, waits for SECOPS_APPROVERS approval, then executes Apply"
  version         = "1.0.0"
  content         = <<-EOF
    flow:
      - type: "terraformPlan"
        name: "Plan"
        step: 100
      - type: "approval"
        name: "SecOps Approval Gate"
        step: 150
        team: "SECOPS_APPROVERS"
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
