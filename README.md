# Terrakube + AWS Emulator End-to-End Demo

An end-to-end Terrakube enterprise demo repository showcasing realistic multi-project governance, RBAC, Infracost, OPA policies, Run Triggers, Variable Collections, drift detection, failure modes, and scalable fleets (from 15 hero workspaces up to 1,000–2,000+ workspaces) against the official [AWS Emulator](https://github.com/aws/aws-emulator) with zero real AWS spend.

## Repository Structure

```text
├── demo.sh                       # Unified CLI: setup, H2 state recovery, hero runs, drift E2E & scaling
├── modules/                      # 6 Private Terrakube Registry modules (folder + tag_prefix)
│   ├── network/                  # Tag: network/v1.0.0      (VPC, IGW, 2x subnets, SG)
│   ├── s3-bucket/                # Tag: s3-bucket/v1.0.0    (S3 bucket, versioning, AES256, public access block)
│   ├── app-compute/              # Tag: app-compute/v1.0.0  (EC2 IMDSv2 + ALB + TG + Listener)
│   ├── rds-database/             # Tag: rds-database/v1.0.0 (PostgreSQL RDS + DB subnet group + SG)
│   ├── eks-cluster/              # Tag: eks-cluster/v1.0.0  (EKS cluster + node group + IAM roles)
│   └── ec2-service/              # Tag: ec2-service/v1.0.0  (Standalone EC2 + SG + IMDSv2)
├── workspaces/                   # 11 reusable workspace definitions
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
│   └── drift-e2e.sh              # Backward-compatible wrapper -> ./demo.sh drift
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

## Quick Start (`./demo.sh`)

Run a single command from the repository root — `./demo.sh init` checks local service health, prompts for a fresh PAT if missing or expired (and saves it to `terrakube-bootstrap/terraform.tfvars`), automatically cleans up stale `terraform.tfstate` after an H2 devcontainer restart, runs `terraform apply`, waits for all 6 Registry modules to index `1.0.0`, and configures the 4 drift-detection workspaces:

```bash
# Default setup (~57 workspaces: 15 hero + 7 fleet per project) — fast on H2
./demo.sh init

# Minimal setup (15 hero workspaces only) + run hero jobs + run drift E2E
./demo.sh init --profile minimal --with-demo --with-drift

# Scale to ~1,000 or ~2,000 workspaces (recommended against Terrakube PostgreSQL stack)
./demo.sh init --profile 1k
./demo.sh init --profile 2k

# Inspect live status, module versions, drift summary, and demo logins
./demo.sh status
```

> [!TIP]
> Restarting the Terrakube Dev Container with H2 wipes the in-memory database. Just run `./demo.sh init` again — it detects that `simple-aws-emulator` no longer exists, clears stale local state automatically, prompts for your new PAT, and re-provisions everything cleanly.

### Enabling Live Infracost Pricing Breakdowns
Terrakube natively runs Infracost when `INFRACOST_API_KEY` is present. By default, `col-finops-workloads` stores `INFRACOST_API_KEY = "ico-dummy-replace-me"`. Replace it with a real Infracost API key either in the Terrakube UI (Organization → Collections → `col-finops-workloads`) or via `./demo.sh init --infracost-key <YOUR_KEY>`.

## Testing Drift Detection End-to-End

The `drift-detection` project is **hero-only** (4 workspaces) so drift counts, alerts, and UI KPIs remain clean and easy to inspect even when scaling the rest of the organization:

| Workspace | Scenario | Bucket / Target |
| :--- | :--- | :--- |
| `12-drift-manual-remediate` | Detect-only drift (`+1 ~2 -0`) with manual UI remediation | `terrakube-drift-manual-demo` |
| `13-drift-auto-remediate` | Opt-in auto-remediation (`driftAutoRemediate = true`) | `terrakube-drift-auto-demo` |
| `14-drift-scheduled-custom` | Custom Quartz cron & timezone + `SECOPS_APPROVERS` approval gate | `terrakube-drift-scheduled-demo` |
| `15-drift-auto-pause-error` | Consecutive plan failures → `driftAutoPaused = true` → UI **Resume** | `drift-missing-vpc` |

### 1. Provision (or Point to a Feature Branch)
```bash
./demo.sh init --branch feat/drift-detection-demo
```

### 2. Run the Automated E2E Drift Flows
All drift commands are built into `./demo.sh drift` (`./scripts/drift-e2e.sh` also works as a backward-compatible wrapper):

```bash
# Run the complete E2E lifecycle (configure -> baseline -> induce drift -> check -> auto-pause)
./demo.sh drift full

# Or execute individual steps:
./demo.sh drift configure
./demo.sh drift baseline
./demo.sh drift induce-drift terrakube-drift-manual-demo
./demo.sh drift check 12-drift-manual-remediate
./demo.sh drift status
```

### 3. Verify in the Terrakube UI
- **Org Overview (`simple-aws-emulator`)** & **Project Overview (`drift-detection`)**: Verify the **Drifted** KPI card and workspace attention rows show `12-drift-manual-remediate` with `+1 ~2 -0`.
- **Workspace List**: Filter by **Drifted** to confirm only drifted workspaces appear.
- **Workspace Overview → Drift**: Inspect the drift check history, then click **Plan & Apply** on `12-drift-manual-remediate` to remediate back to `clean`.
- **Workspace Settings → Drift Detection**: Confirm `15-drift-auto-pause-error` displays the auto-paused banner after repeated failures and test **Resume**.
