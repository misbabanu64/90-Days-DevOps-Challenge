# Multi-Account & Multi-Region Terraform Architecture (20 AWS Accounts, 2 Regions)

**Prompt:** Manage baseline networking, IAM, and EKS clusters across 20 AWS accounts and 2 regions using Terraform.

## 1. State Isolation
- **One state file per account + region + layer** instead of a single monolithic state file.
- **Example S3 key structure:**
  - `prod-account-01/ap-south-1/network/terraform.tfstate`
  - `prod-account-01/ap-south-1/iam/terraform.tfstate`
  - `prod-account-01/ap-south-1/eks/terraform.tfstate`
  - `prod-account-01/us-east-1/network/terraform.tfstate`
- **Benefits:**
  - Keeps blast radius small—a mistake in `network` or `dev` cannot break `prod` or `eks`.
  - Keeps `terraform plan` and `apply` fast.
  - Remote S3 backend with encryption enabled, versioning on, and DynamoDB state locking to prevent concurrent runs.

## 2. Repository & Module Versioning
- **Shared Modules Repo:** Publish reusable, tested modules (`vpc`, `iam`, `eks`) in a dedicated Git repository or private Terraform registry.
- **Version Pinning:** Use Git tags/semantic versioning:
  - Production accounts stay pinned to tested releases (e.g., `v1.4.0`).
  - Sandbox/Dev accounts test newer versions first (e.g., `v1.5.0`) before promoting to prod.
- **Live Config Repo:** Separate directories per `account/region/layer` referencing pinned module versions.

## 3. Authentication & Security
- **No Long-Lived AWS Access Keys:** Use **GitHub Actions OIDC** to authenticate to a central CI/CD IAM role.
- **Cross-Account Execution:** The central CI role performs `sts:AssumeRole` into each target account's least-privilege Terraform execution role.
- **Secrets Hygiene:** Never commit `.tfstate`, state backups, or secret `.tfvars` files to Git.

## 4. Safe Rollouts & Drift Detection
- **PR Checks:** Automated `terraform fmt -check`, `terraform validate`, `terraform plan`, and policy scans (TFLint/Checkov/Trivy) run on every Pull Request.
- **Wave-Based Rollout:**
  1. **Wave 1 (Canary):** Deploy to 1 sandbox/canary account and verify.
  2. **Wave 2 (Non-Prod):** Roll out to remaining dev/staging accounts.
  3. **Wave 3 (Production):** Roll out to prod accounts in batches with **manual approval gates** before `terraform apply`.
- **Drift Detection:** Schedule a nightly read-only `terraform plan` job across accounts/regions to alert the team immediately on unauthorized AWS Console changes.
