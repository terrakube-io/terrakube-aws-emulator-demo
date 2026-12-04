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
│   └── 10-chaos-opa-hard-fail/
├── policies/                     # OPA Rego Policy Bundles + Docker unit tests
│   ├── required-tags/            # soft_mandatory (global)
│   └── security-guardrails/      # hard_mandatory (project-scoped)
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

## Demo LDAP Personas & Project RBAC

Defined in `terrakube/.devcontainer/ldif/config-ldap.ldif` / `scripts/setup/devcontainer/ldif/config-ldap.ldif`:

| Email | Password | LDAP Group | Access Scope |
| :--- | :--- | :--- | :--- |
| `admin@example.com` | `admin` | `TERRAKUBE_ADMIN` | Full org admin across all 6 projects |
| `platform@example.com` | `platform` | `PLATFORM_ENGINEERS` | `write` on foundation/data/eks; `read` on app/finops/chaos |
| `aws@example.com` | `azure` | `AWS_DEVELOPERS` | `write` on `app-services` & `sandbox-chaos`; `read` on foundation |
| `finops@example.com` | `finops` | `FINOPS_TEAM` | `write` on `finops-workloads`; `plan` on `app-services` |
| `secops@example.com` | `secops` | `SECOPS_APPROVERS` | Approval gates (`approve_job`) & `soft_mandatory` OPA overrides |
| `viewer@example.com` | `viewer` | `AUDIT_VIEWERS` | `read` on `platform-foundation` & `platform-data` only |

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
