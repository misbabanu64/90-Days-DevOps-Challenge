# Day 59: Terraform CI/CD with GitHub Actions

## Objective
Build an automated GitHub Actions Continuous Integration (CI) workflow that checks Terraform configurations on every push and pull request to `main`—automating formatting, initialization, validation, and planning without deploying any cloud infrastructure.

---

## Repository & Workflow Details
* **Repository:** `https://github.com/misbabanu64/90-Days-DevOps-Challenge`
* **Workflow Path:** `.github/workflows/terraform-ci.yml`
* **Terraform Working Directory:** `Day-59-Terraform-CICD`

### Complete Workflow YAML (`.github/workflows/terraform-ci.yml`)
```yaml
name: Terraform CI

on:
  push:
    branches: [ "main" ]
  pull_request:
    branches: [ "main" ]

permissions:
  contents: read

jobs:
  terraform-check:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: Day-59-Terraform-CICD

    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3

      - name: Format
        run: terraform fmt -check -recursive

      - name: Initialize
        run: terraform init -backend=false

      - name: Validate
        run: terraform validate

      - name: Plan
        run: terraform plan -input=false -lock=false
```

---

## Step-by-Step Lab Execution & Verification

1. **Setup Working Directory:**
   Created `Day-59-Terraform-CICD` with reusable Terraform configuration files (`main.tf`) and an `evidence/` directory for output verification.
   ```bash
   mkdir -p Day-59-Terraform-CICD/evidence
   cp Day-58-Terraform-validation/*.tf Day-59-Terraform-CICD/
   ```

2. **Configure CI Workflow:**
   Added `.github/workflows/terraform-ci.yml` at the repository root with `working-directory: Day-59-Terraform-CICD` and pushed to `main`.

3. **Initial Run & Fix (`Plan` Variable Default):**
   * Initial push triggered `Terraform CI` but failed at `terraform plan` due to an unset required variable (`environment`) with no default value under `-input=false`.
   * Added `default = "dev"` to `variable "environment"` in `main.tf`, formatted with `terraform fmt`, and pushed to `main`.
   * Confirmed all steps (`Format`, `Initialize`, `Validate`, `Plan`) passed with a green check.

4. **Negative Testing via Feature Branch (`test-day59`):**
   * Created branch `test-day59` (`git checkout -b test-day59`), intentionally introduced a formatting/syntax error in `main.tf`, pushed the branch, and opened Pull Request `#1` into `main`.
   * Confirmed the PR status check (`Terraform CI / terraform-check`) automatically executed and failed at the validation/formatting check.

5. **Fix & Pull Request Merge:**
   * Fixed the error in `main.tf` and pushed the update to `test-day59`.
   * Verified the workflow re-ran automatically and passed (`All checks have passed`), then merged PR `#1` into `main`.

---

## Workflow Architecture Explanation
* **Triggers (`on`):** Listens for `push` and `pull_request` events targeting the `main` branch so code is validated both before and after merging.
* **Permissions (`permissions`):** Restricted to `contents: read` (principle of least privilege) so the runner can only read repository files and cannot modify repo contents.
* **Runner (`runs-on`):** Uses `ubuntu-latest`, a fresh GitHub-hosted Linux VM provisioned per workflow run.
* **Jobs (`terraform-check`):** Defines a single isolated job executing all Terraform verification steps sequentially inside `Day-59-Terraform-CICD`.
* **Steps:**
  1. `actions/checkout@v4`: Checks out repository files into the runner workspace.
  2. `hashicorp/setup-terraform@v3`: Installs and configures the Terraform CLI binary.
  3. `terraform fmt -check -recursive`: Fails the build if `.tf` files do not adhere to canonical HCL formatting.
  4. `terraform init -backend=false`: Downloads required providers locally without authenticating to or initializing a remote state backend.
  5. `terraform validate`: Verifies syntax, resource attributes, and internal configuration consistency.
  6. `terraform plan -input=false -lock=false`: Generates an execution plan non-interactively without acquiring a state lock.

---

## Why This Workflow Does Not Run `terraform apply`
* **Preventing Unintended Infrastructure Changes:** Automatically running `terraform apply` on pushes or pull requests could modify, recreate, or destroy live cloud resources without human review.
* **Separation of CI and CD:** Pull request pipelines handle Continuous Integration (code quality, validation, and plan preview), whereas Continuous Deployment (`apply`) belongs in a separate stage gated by protected environments and manual approvals.
* **Zero Credentials & Cost Safety:** Because `apply` is excluded and `-backend=false` is used, no AWS credentials, secrets, or billable cloud resources are created during CI runs.

---

## Branch Protection & Security Best Practices
* **Branch Protection Rules:** Enforcing `Require status checks to pass before merging` on `main` (selecting `terraform-check`) blocks broken or unformatted Terraform code from being merged.
* **Minimal Workflow Permissions:** Explicitly declaring `contents: read` prevents compromised steps from pushing unauthorized commits or tags.
* **Secrets & State Hygiene:** Never commit `.tfstate`, `.tfstate.backup`, cloud credentials, or sensitive `.tfvars` files; store cloud secrets in GitHub Encrypted Secrets or OIDC roles when deploying.
* **Immutable Action Pinning:** Pin third-party actions (`actions/checkout`, `hashicorp/setup-terraform`) to verified major releases or full commit SHAs in production environments to mitigate supply-chain risks.

---

## Output & Verification Evidence
* **01 — Successful Actions Run (`main`):** ![Successful Actions Run](evidence/01-successful-actions-run.png)
* **02 — Failed Actions Run (Intentional Error):** ![Failed Actions Run](evidence/02-failed-actions-run.png)
* **03 — Corrected Passing Run:** ![Corrected Passing Run](evidence/03-corrected-passing-run.png)
* **04 — Pull Request CI Check Passed:** ![Pull Request CI Check](evidence/04-pull-request-ci-check.png)

---

## Interview Q&A Summary
* **What is CI/CD for IaC?** Automated testing, validation, and controlled deployment of infrastructure code (like Terraform) on version control events to catch errors early and ensure repeatable infrastructure changes.
* **`push` vs `pull_request` triggers:** `push` runs when commits are pushed directly to a branch (post-merge verification on `main`), whereas `pull_request` runs on PR creation/updates to validate proposed changes before merging.
* **What does `terraform init -backend=false` do?** Initializes the working directory and downloads provider plugins without configuring or connecting to a remote state backend (such as S3), allowing CI to run without cloud credentials.
* **What is branch protection?** Repository rules that safeguard critical branches like `main` by requiring pull request reviews and passing CI status checks before allowing merges.
