# Day 85: Terraform & IaC Interview Sprint — State, Drift & Multi-Account

## Overview
Day 85 of the **#90DaysOfDevOps** (DevOps Winter Arc) focuses on sharpening Terraform and Infrastructure as Code (IaC) interview readiness. This sprint combines a hands-on local drift detection and zero-destruction refactoring lab, six production incident playbooks, and ten high-yield spoken interview questions.

This lab uses only the Terraform `local` provider, requiring **zero AWS resources and zero cloud charges**.

---

## Core Revision Topics
- **State & Backends:** Why state exists, remote S3 backends with encryption, versioning, and state locking, and splitting state by environment/layer to limit blast radius.
- **Modules & Reusability:** Root vs. child modules, semantic version pinning, input validation blocks, precondition/postcondition checks, and clean outputs.
- **Expressions & Lifecycle:** `for_each` vs. `count` (index-shift danger), dynamic blocks, `create_before_destroy`, `prevent_destroy`, and `ignore_changes`.
- **Safe Refactoring & Drift:** Declarative `moved` and `import` blocks, `terraform plan -detailed-exitcode` for automated drift detection, and `-replace`.
- **Multi-Account, Multi-Region & CI/CD:** Separate directories vs. workspaces, AWS IAM `assume_role`, provider alias, OIDC authentication, plan-on-PR, and gated applies.

---

## Practical Lab: Live Drift Detection & Zero-Destroy Refactoring

### 1. Project Setup
```bash
cd ~/90-Days-DevOps-Challenge
mkdir -p Day-85-terraform-sprint/screenshots
cd Day-85-terraform-sprint
```

### 2. Initial Configuration (`main.tf`)
```hcl
terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

resource "local_file" "app_config" {
  filename = "${path.module}/prod-config.txt"
  content  = "env=prod;version=1.0"
}
```

### 3. Initialize & Apply
```bash
terraform init
terraform apply -auto-approve
cat prod-config.txt
```
Output confirmed `prod-config.txt` was created with content:
```text
env=prod;version=1.0
```

### 4. Simulate & Detect Manual Drift
To simulate someone modifying a managed resource outside Terraform (e.g., a manual console hotfix):
```bash
echo "env=prod; version=manual-hotfix" > prod-config.txt
terraform plan -detailed-exitcode
echo "Plan exit code: $?"
```
Exit code meanings:
- `0` = No differences
- `1` = Error
- `2` = Drift / changes detected

Reconciled drift back to the declared state:
```bash
terraform apply -auto-approve
```

### 5. Safe Refactoring with `moved` Block (Zero Destroy)
Renamed `resource "local_file" "app_config"` to `resource "local_file" "service_config"` in `main.tf` and added a declarative `moved` block:
```hcl
terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

resource "local_file" "service_config" {
  filename = "${path.module}/prod-config.txt"
  content  = "env=prod;version=1.0"
}

moved {
  from = local_file.app_config
  to   = local_file.service_config
}
```

Running `terraform plan` confirmed that `local_file.app_config` **has moved to** `local_file.service_config` with **0 to add, 0 to destroy**.

---

## Screenshots

### 1. Manual Drift Detected (`Plan exit code: 2`)
![Drift Detection Exit Code 2](screenshots/01-drift-exit-code-2.png)

### 2. Zero-Destroy Refactoring (`moved` block)
![Moved Block Zero Destroy](screenshots/02-moved-block-zero-destroy.png)

---

## 6 Essential Terraform Production Playbooks

| Production Scenario | First Checks / Commands | Safe Resolution |
| :--- | :--- | :--- |
| **Stuck State Lock** | Check CI/CD logs to confirm no active apply is running | Release lock with `terraform force-unlock <LOCK_ID>` only after verifying no concurrent run exists |
| **Manual Console Drift** | `terraform plan -detailed-exitcode` | Either adopt the hotfix into HCL or run `apply` to revert the manual console change |
| **Rename Without Destroy** | `terraform plan` (check for `-/+` replace) | Add a declarative `moved { from = ... to = ... }` block so state updates in place |
| **Corrupted / Lost State** | Check S3 bucket object versioning | Restore last known good state version from S3; if none exists, reconstruct with `import` blocks |
| **Index Shift with `count`** | `terraform plan` shows mass recreation | Migrate from list-indexed `count` to key-indexed `for_each` using `moved` blocks |
| **Secret Leaked in State** | Audit state backend IAM & KMS encryption | Rotate the secret immediately, restrict S3 state bucket access, and fetch runtime secrets from Vault/Secrets Manager |

---

## High-Yield Interview Questions (Spoken Sprint)
1. Why does Terraform require a state file, and what breaks if two engineers run `terraform apply` simultaneously without state locking?
2. Explain why `for_each` is generally safer than `count` when managing multiple subnets, IAM users, or EC2 instances.
3. How do you rename a resource or move it into a child module in production without destroying and recreating live infrastructure?
4. Compare Terraform Workspaces with separate environment directories—when are workspaces fine, and when should you avoid them?
5. How do you design a Terraform repository and CI/CD pipeline to manage 20 AWS accounts across two regions safely?
6. What does `terraform plan -detailed-exitcode` return, and how do teams use it to build automated nightly drift detection?
7. If you mark an input variable as `sensitive = true`, is the value hidden from `terraform.tfstate`? How do you truly protect sensitive state?
8. What is the difference between `terraform init -backend=false` in CI validation and a full `terraform init` during deployment?
9. How do you deploy resources into two AWS regions (e.g., primary + DR region) within the same Terraform root module?
10. Explain the risks of `ignore_changes` and `terraform state rm`—when are they appropriate, and what can go wrong?

---

## Cleanup & Safety
Finished the lab by destroying the local resource and verifying `prod-config.txt` was removed:
```bash
terraform destroy -auto-approve
ls -la
```
Output confirmed: `Destroy complete! Resources: 1 destroyed.`

Added a `.gitignore` file to ensure sensitive and local state files are never committed to Git:
```gitignore
.terraform/
*.tfstate
*.tfstate.*
*.tfvars
```
