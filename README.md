# Terrakube + AWS Emulator End-to-End Demo

An end-to-end Terrakube reference repository demonstrating how to deploy AWS infrastructure locally against the official [AWS Emulator](https://github.com/aws/aws-emulator) without a real AWS account.

## What This Repository Demonstrates

- **Private Terrakube Registry Modules** (`modules/`): Versioned via monorepo `folder` + `tag_prefix` (`network/v1.0.0`, `s3-bucket/v1.0.0`, `app-compute/v1.0.0`).
- **Multi-Project Workspaces** (`workspaces/`): Organized into `platform-foundation`, `platform-data`, and `app-services`.
- **Workspace Run Triggers**: Applying `01-platform-network` automatically queues a downstream run in `03-app-workload`.
- **OPA Policy Governance** (`policies/`):
  - `required-tags` (`soft_mandatory`): Enforces `Environment` and `Owner` tags (supports SecOps override).
  - `security-guardrails` (`hard_mandatory`): Enforces S3 public access blocks, EC2 IMDSv2, and allowed instance types (`t3.micro`, `t3.small`, `t3.medium`).
- **Declarative Bootstrap** (`terrakube-bootstrap/`): Uses `terraform-provider-terrakube` to provision the `simple-aws-emulator` organization and all Terrakube resources.

## Repository Structure

```text
├── modules/
│   ├── network/                  # Tag: network/v1.0.0 (VPC, IGW, 2x subnets, SG)
│   ├── s3-bucket/                # Tag: s3-bucket/v1.0.0 (S3 bucket, versioning, AES256, public access block)
│   └── app-compute/              # Tag: app-compute/v1.0.0 (EC2 instance with IMDSv2 + ALB + TG + Listener)
├── workspaces/
│   ├── 01-platform-network/      # Project: platform-foundation (Upstream)
│   ├── 02-platform-storage/      # Project: platform-data
│   └── 03-app-workload/          # Project: app-services (Downstream via Run Trigger)
├── policies/
│   ├── required-tags/            # soft_mandatory OPA policy + unit tests
│   └── security-guardrails/      # hard_mandatory OPA policy + unit tests
└── terrakube-bootstrap/          # Terraform stack to provision simple-aws-emulator in Terrakube
```

## Prerequisites

1. Terrakube Dev Container running with `aws-emulator` at `https://aws-emulator.localhost`.
2. Organization environment variables configured in Terrakube (provisioned automatically by `terrakube-bootstrap/`):
   - `AWS_ENDPOINT_URL=https://aws-emulator.localhost`
   - `AWS_ACCESS_KEY_ID=test`
   - `AWS_SECRET_ACCESS_KEY=test`
   - `AWS_DEFAULT_REGION=us-east-1`

## Quick Start (Bootstrap)

```bash
cd terrakube-bootstrap
terraform init
terraform apply \
  -var="terrakube_endpoint=https://terrakube-api.localhost" \
  -var="terrakube_token=<YOUR_TERRAKUBE_PAT>"
```
