# Terraform State Scenarios & Refactoring Notes

## 1. Declarative `moved` Block Example
When renaming a resource or moving it into a module, add a `moved` block instead of letting Terraform destroy and recreate live infrastructure:

moved {
  from = aws_subnet.private
  to   = module.network.aws_subnet.private
}

### Why `moved` is Safer Than Manual `terraform state mv` in a Team
- **Version-controlled & peer-reviewed:** Changes live in Git and go through Pull Request review alongside the HCL refactor.
- **Automated & repeatable:** Every engineer and CI/CD pipeline gets the same state migration automatically during `terraform plan` / `apply`, instead of relying on someone running a one-off manual CLI command.
- **Visible plan output:** Reviewers can confirm Terraform plans a state address update (zero destroys/recreates) before merging.
- **Lower human error:** Avoids typos or accidental partial state edits against production remote state.

## 2. Why a Single Giant State File Is an Operational Anti-Pattern
- **Huge blast radius:** One bad edit or accidental destroy can impact every environment (dev, staging, prod) and every layer (VPC, IAM, EKS) at once.
- **Slow `plan` and `apply`:** Refreshing hundreds or thousands of resources in one state makes every run slow and timeout-prone.
- **Lock contention:** Only one engineer or CI job can hold the state lock at a time, blocking unrelated teams from deploying.
- **Security & access control limits:** Anyone with access to the state file can potentially read sensitive outputs across all environments, violating least-privilege boundaries.
