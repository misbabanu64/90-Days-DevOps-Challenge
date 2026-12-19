# Day 78 — Interview Mode: Terraform & IaC Scenarios

**Assignment:** State Recovery, Drift Handling & Multi-Account Architecture  
**Mode:** Offline architecture and code-review drills (zero AWS resources, zero cloud cost)

## Overview
This session covers senior-level Terraform and Infrastructure as Code (IaC) interview scenarios, including remote state locking, drift resolution, safe refactoring, and managing 20+ AWS accounts across multiple regions.

## Files in This Folder
- `fixed-main.tf` — Refactored Terraform configuration fixing four production risks from the flawed baseline snippet.
- `multi-account-design.md` — Enterprise architecture design for managing baseline networking, IAM, and EKS across 20 AWS accounts and 2 regions.
- `state-scenarios-notes.md` — Declarative `moved` block example, comparison against manual `terraform state mv`, and explanation of why a monolithic state file is an operational anti-pattern.

## Scenario Drill 1 — Risks Identified & Fixed (`fixed-main.tf`)
1. **Unpinned Versions:** Added `terraform { required_version = ">= 1.6.0, < 2.0.0" }` and `required_providers` pinning `hashicorp/aws` to `~> 5.0`.
2. **Local State Risk:** Configured a remote S3 backend with `encrypt = true` and DynamoDB state locking (`terraform-state-locks`) instead of defaulting to local `terraform.tfstate`.
3. **`count` Index Shifting:** Replaced `count = length(var.subnets)` with `for_each = toset(var.subnets)` so removing a CIDR block does not shift indexes and destroy/recreate healthy subnets.
4. **Missing Variable Validation:** Added explicit `type = list(string)` and a `validation` block checking that `var.subnets` is non-empty and contains valid IPv4 CIDR blocks.

## Scenario Drill 2 — Multi-Account & Multi-Region Design (`multi-account-design.md`)
- **State Isolation:** Separate remote state per `account/region/layer` (e.g., `prod-account-01/ap-south-1/network/terraform.tfstate`).
- **Module Versioning:** Shared modules (`vpc`, `iam`, `eks`) pinned by semantic version tags (`v1.4.0` in prod, `v1.5.0` tested in sandbox/dev first).
- **Authentication:** GitHub Actions OIDC to a central CI role, then `sts:AssumeRole` into least-privilege target account roles.
- **Safe Rollouts & Drift Detection:** PR checks (`fmt`, `validate`, `plan`, TFLint/Checkov/Trivy), wave-based rollouts (canary -> non-prod -> prod with manual approval gates), and nightly read-only `terraform plan` drift checks.

## Terraform Incident & State Scenarios Quick-Reference
- **Console Drift (Security Group edited manually):** Run `terraform plan` to inspect drift; revert via `apply` if unauthorized or update HCL if intentional, then restrict Console write IAM.
- **Concurrent `apply`:** Remote backend state locking blocks the second run. If a crashed CI job leaves a stale lock, verify no run is active before using `terraform force-unlock <LOCK_ID>`.
- **Rename/Move Resource:** Use a declarative `moved` block instead of manual `terraform state mv` so changes are version-controlled and peer-reviewed.
- **Adopt Existing Resource:** Use a declarative `import` block (or `terraform import`), write matching HCL, and verify `terraform plan` shows zero unintended changes.

## Submission Checklist Status
- [x] `fixed-main.tf` created with pinned providers, remote backend, typed/validated variables, and `for_each`.
- [x] `multi-account-design.md` created covering the 20-account, 2-region architecture and rollout waves.
- [x] `moved` block example and explanation documented in `state-scenarios-notes.md`.
- [x] Single giant state file anti-pattern explained in `state-scenarios-notes.md`.
- [x] Offline safety maintained (no AWS resources created, no real `.tfstate` or secret `.tfvars` committed).

> Note: Screenshots were not required by the Day 78 assignment PDF and were intentionally skipped.
