# Terrakube + AWS Emulator End-to-End Demo

An end-to-end Terrakube enterprise demo repository showcasing realistic multi-project governance, RBAC, Infracost, OPA policies, Run Triggers, Variable Collections, failure modes, and scalable fleets (from ~53 to 1,000–2,000+ workspaces) against the official [AWS Emulator](https://github.com/aws/aws-emulator) with zero real AWS spend.

## Repository Structure

```text
├── modules/                      # 6 Private Terrakube Registry modules (folder + tag_prefix)
│   ├── network/                  # Tag: network/v1.0.0      (VPC, IGW, 2x subnets, SG)
│   ├── s3-bucket/                # Tag: s3-bucket/v1.0.0    (S3 bucket, versioning, AES256, public access block)
│   ├── app-compute/              # Tag: app-compute/v1.0.0  (EC2 IMDSv2 + ALB + TG + Listener)
│   ├── rds-database/             # Tag: rds-database/v1.0.0 (PostgreSQL RDS + DB subnet group + SG)
│   ├── eks-cluster/              # Tag: eks-cluster/v1.0.0  (EKS cluster + node group + IAM roles)
│   └── ec2-service/              # Tag: ec2-service/v1.0.0  (Standalone EC2 + SG + IMDSv2)
├── workspaces/                   # 10 reusable workspace definitions
│   ├── 01-platform-network/
│   ├── 02-platform-storage/
│   ├── 03-app-workload/
│   ├── 04-rds-database/
│   ├── 05-eks-cluster/
│   ├── 06-ec2-fleet/
│   ├── 07-finops-app/
│   ├── 08-chaos-plan-fail/
│   ├── 09-chaos-apply-fail/
│   ├── 10-chaos-opa-hard-fail/
│   └── 11-drift-s3-app/          # Self-contained S3 workspace for drift detection E2E
├── policies/                     # OPA Rego Policy Bundles + Docker unit tests
│   ├── required-tags/            # soft_mandatory (global)
│   └── security-guardrails/      # hard_mandatory (project-scoped)
├── scripts/
│   └── drift-e2e.sh              # Automated curl/jq Drift Detection E2E helper
└── terrakube-bootstrap/          # Pure Terraform stack provisioning simple-aws-emulator
```

## Projects, Governance & Templates

| Project | Collection | OPA Guardrails | Workflow Template | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `platform-foundation` | `col-platform-foundation` | `required-tags` (`soft_mandatory`) | `Plan and Apply` | Upstream VPC/IGW/Subnets (fires Run Triggers) |
| `platform-data` | `col-platform-data` | `required-tags` + `security-guardrails` (`hard_mandatory`) | `Plan and Apply` | Encrypted S3 buckets & private RDS Postgres |
| `app-services` | `col-app-services` | `required-tags` + `security-guardrails` (`hard_mandatory`) | `Plan and Apply` | EC2 + ALB workloads (triggered by foundation) |
| `eks-platform` | `col-eks-platform` | `required-tags` + `security-guardrails` (`hard_mandatory`) | `Plan, Approval and Apply` | EKS clusters gated by `SECOPS_APPROVERS` |
| `finops-workloads`    | `col-finops-workloads`    | `required-tags` (`soft_mandatory`)                        | `Plan and Apply`                    | Cost-monitored via native `INFRACOST_API_KEY` |
| `sandbox-chaos` | `col-sandbox-chaos` | `required-tags` + `security-guardrails` (`hard_mandatory`) | Mixed (`Plan and Apply` / `Approval`) | Plan fail, apply fail, OPA block, approval gate |
| `drift-detection` | `col-drift-detection` | `required-tags` + `security-guardrails` (`hard_mandatory`) | Mixed (`Plan and Apply` / `Approval`) | E2E drift scenarios (manual, auto-remediate, custom cron, auto-pause) |

## Demo LDAP Personas & Project RBAC

Defined in `terrakube/.devcontainer/ldif/config-ldap.ldif` / `scripts/setup/devcontainer/ldif/config-ldap.ldif`:

| Email | Password | LDAP Group | Access Scope |
| :--- | :--- | :--- | :--- |
| `admin@example.com` | `admin` | `TERRAKUBE_ADMIN` | Full org admin across all 7 projects |
| `platform@example.com` | `platform` | `PLATFORM_ENGINEERS` | `write` on foundation/data/eks/drift-detection; `read` on app/finops/chaos |
| `aws@example.com` | `azure` | `AWS_DEVELOPERS` | `write` on `app-services`, `sandbox-chaos` & `drift-detection`; `read` on foundation |
| `finops@example.com` | `finops` | `FINOPS_TEAM` | `write` on `finops-workloads`; `plan` on `app-services` |
| `secops@example.com` | `secops` | `SECOPS_APPROVERS` | Approval gates (`approve_job`) & `soft_mandatory` OPA overrides |
| `viewer@example.com` | `viewer` | `AUDIT_VIEWERS` | `read` on `platform-foundation`, `platform-data` & `drift-detection` |

## Quick Start & Scaling to 1,000–2,000 Workspaces

Create `terrakube-bootstrap/terraform.tfvars` with your local PAT (`terrakube_token = "<PAT>"`):

```bash
cd terrakube-bootstrap
terraform init

# Default: ~53 workspaces (11 hero + 7 fleet per project) — fast on H2
terraform apply

# Scale to ~1,000 workspaces (recommended against Terrakube PostgreSQL stack):
terraform apply -var="fleet_workspaces_per_project=165" -parallelism=30

# Scale to ~2,000 workspaces:
terraform apply -var="fleet_workspaces_per_project=332" -parallelism=30
```

### Enabling Live Infracost Pricing Breakdowns
Terrakube natively runs Infracost when `INFRACOST_API_KEY` is present. By default, `col-finops-workloads` stores `INFRACOST_API_KEY = "ico-dummy-replace-me"`. Replace it with a real Infracost API key either in the Terrakube UI (Organization → Collections → `col-finops-workloads`) or via `-var="infracost_api_key=<YOUR_KEY>"`.

## Testing Drift Detection End-to-End

The `drift-detection` project is **hero-only** (4 workspaces) so drift counts, alerts, and UI KPIs remain clean and easy to inspect even when scaling the rest of the organization:

| Workspace | Scenario | Bucket / Target |
| :--- | :--- | :--- |
| `12-drift-manual-remediate` | Detect-only drift (`+1 ~2 -0`) with manual UI remediation | `terrakube-drift-manual-demo` |
| `13-drift-auto-remediate` | Opt-in auto-remediation (`driftAutoRemediate = true`) | `terrakube-drift-auto-demo` |
| `14-drift-scheduled-custom` | Custom Quartz cron & timezone + `SECOPS_APPROVERS` approval gate | `terrakube-drift-scheduled-demo` |
| `15-drift-auto-pause-error` | Consecutive plan failures → `driftAutoPaused = true` → UI **Resume** | `drift-missing-vpc` |

### 1. Provision (or Update) the Demo Stack
To point workspaces at this feature branch before merging to `main`:

```bash
cd terrakube-bootstrap
terraform apply -var="demo_repository_branch=feat/drift-detection-demo"
```

### 2. Run the Automated E2E Helper (`scripts/drift-e2e.sh`)
`scripts/drift-e2e.sh` requires only `curl` and `jq` (it reads `terrakube_token` from `terrakube-bootstrap/terraform.tfvars` if `TERRAKUBE_TOKEN` is unset):

```bash
# Run the complete E2E lifecycle (configure -> baseline -> induce drift -> check -> auto-pause)
./scripts/drift-e2e.sh full

# Or execute individual steps:
./scripts/drift-e2e.sh configure
./scripts/drift-e2e.sh baseline
./scripts/drift-e2e.sh induce-drift terrakube-drift-manual-demo
./scripts/drift-e2e.sh check 12-drift-manual-remediate
./scripts/drift-e2e.sh status
```

### 3. Verify in the Terrakube UI
- **Org Overview (`simple-aws-emulator`)** & **Project Overview (`drift-detection`)**: Verify the **Drifted** KPI card and workspace attention rows show `12-drift-manual-remediate` with `+1 ~2 -0`.
- **Workspace List**: Filter by **Drifted** to confirm only drifted workspaces appear.
- **Workspace Overview → Drift**: Inspect the drift check history, then click **Plan & Apply** on `12-drift-manual-remediate` to remediate back to `clean`.
- **Workspace Settings → Drift Detection**: Confirm `15-drift-auto-pause-error` displays the auto-paused banner after repeated failures and test **Resume**.
