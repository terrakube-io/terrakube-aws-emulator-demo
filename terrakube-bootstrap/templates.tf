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

resource "terrakube_organization_template" "plan_infracost_apply" {
  name            = "Plan with Infracost and Apply"
  organization_id = terrakube_organization.demo.id
  description     = "Runs Terraform Plan, executes Infracost breakdown when INFRACOST_KEY is configured, then applies"
  version         = "1.0.0"
  content         = <<-EOF
    flow:
      - type: "terraformPlan"
        name: "Plan + Infracost"
        step: 100
        commands:
          - runtime: "GROOVY"
            priority: 100
            after: true
            script: |
              import Infracost

              String key = System.getenv("INFRACOST_KEY") ?: ""
              if (key.isEmpty() || key == "ico-dummy-replace-me") {
                println "INFRACOST_KEY is set to placeholder; skipping Infracost binary download."
              } else {
                String credentials = "version: \"0.1\"\napi_key: " + key + "\npricing_api_endpoint: https://pricing.api.infracost.io\n"
                new Infracost().loadTool("$workingDirectory", "$bashToolsDirectory", "0.10.39", credentials)
                println "Infracost download completed."
              }
          - runtime: "BASH"
            priority: 200
            after: true
            script: |
              if [ -z "$INFRACOST_KEY" ] || [ "$INFRACOST_KEY" = "ico-dummy-replace-me" ]; then
                echo "[Infracost] INFRACOST_KEY is still the dummy placeholder (ico-dummy-replace-me)."
                echo "[Infracost] Update INFRACOST_KEY in collection col-finops-workloads with a real API key to enable live cost breakdowns."
              else
                terraform show -json terraformLibrary.tfPlan > plan.json
                infracost breakdown --path plan.json
              fi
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
