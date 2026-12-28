# Whiteboard Design 2: Enterprise CI/CD & GitOps Platform (50+ Services)

**Prompt:** Design a standardized, secure delivery platform for 50 microservices deployed to Amazon EKS across dev, staging, and prod with automated rollbacks and supply-chain verification.

## 1. Requirements & SLOs
- **Scale:** 50+ microservices across `dev`, `staging`, and `prod` environments.
- **Security:** Zero static AWS credentials, immutable image tags, supply-chain signing/verification, and strict namespace isolation.
- **Reliability:** Automated canary rollbacks on SLO breaches with zero-downtime deployments.

## 2. High-Level Architecture Flow
Developer PR
  |
GitHub Actions (Unit Tests + Gitleaks + SonarQube)
  |
Docker Build (Git SHA Tag) -> Trivy Scan + SBOM + Cosign Sign -> Push to ECR (OIDC)
  |
PR to GitOps Repo -> ArgoCD Reconciles EKS (Kustomize / Helm Overlays)
  |
Kyverno Verifies Image Signature
  |
Argo Rollouts (Canary + Prometheus SLO Gate)

## 3. Tool Choices
- **CI:** GitHub Actions with OIDC federation to AWS.
- **Security & Supply Chain:** Gitleaks, SonarQube, Trivy, SBOM generation, Cosign signing, Kyverno admission controller.
- **Registry:** Amazon ECR (immutable tags with Git SHA).
- **GitOps & CD:** ArgoCD with Kustomize/Helm overlays + Argo Rollouts.
- **Observability Gate:** Prometheus SLO metrics for automated canary analysis.

## 4. Scaling
- **Standardization:** Reusable GitHub Actions workflows and shared Helm/Kustomize templates avoid duplicating pipeline config across 50+ services.
- **Runners:** Auto-scaled self-hosted or ephemeral CI runners handle concurrent builds.
- **Cluster:** Karpenter scales EKS worker nodes dynamically across namespaces.

## 5. Availability
- **GitOps Pull Model:** ArgoCD reconciles desired state continuously and self-heals manual drift.
- **Progressive Delivery:** Argo Rollouts shifts traffic gradually (e.g., 10% -> 50% -> 100%) and aborts automatically if Prometheus 5xx error rate breaches threshold.

## 6. Security
- **Zero Static Keys:** GitHub Actions uses OIDC federation to assume short-lived IAM roles for ECR pushes.
- **Immutable Tags:** Only Git SHA tags are deployed (never `:latest`).
- **Admission Control:** Kyverno blocks unsigned or unverified images from running in EKS.
- **Multi-Tenancy:** Namespace-per-team isolation with RBAC, ResourceQuotas, and default-deny NetworkPolicies.

## 7. Observability
- **Metrics:** Prometheus tracks deployment success, latency, and 5xx error rates per microservice.
- **Auditability:** Every production change is tracked as a signed Git commit and PR in the GitOps repo.
- **Alerts:** Failed syncs, Kyverno rejections, and canary aborts alert Slack/PagerDuty.

## 8. Failure Modes
- **Bad Release:** Prometheus detects rising 5xx errors -> Argo Rollouts automatically aborts and rolls back to the previous stable revision.
- **Compromised Image:** Missing or invalid Cosign signature -> Kyverno rejects the pod before scheduling.
- **Noisy Neighbor Service:** ResourceQuota and LimitRange prevent one team's traffic spike from starving other services.

## 9. Disaster Recovery
- **Stateless Rebuild:** Because everything lives in Git (application manifests + Terraform), ArgoCD can bootstrap a fresh EKS cluster from GitOps repos quickly.
- **Registry Protection:** ECR replication and immutable image retention allow instant rollbacks to older SHAs.

## 10. Cost Optimization
- **Ephemeral Runners:** Spin up CI runners only during builds instead of paying for idle servers.
- **ECR Lifecycle Policies:** Automatically expire old untagged or unused non-prod images.
- **Right-Sizing:** ResourceQuotas prevent teams from over-provisioning CPU/memory requests.

## Key Trade-Offs
1. **GitOps (ArgoCD) vs. Push-Based CI/CD:** GitOps provides stronger security (cluster credentials never leave EKS), drift detection, and easy Git-based rollbacks.
2. **Git SHA Tags vs. `:latest`:** `:latest` breaks reproducibility and rollback safety; immutable SHA tags guarantee exact auditability.
3. **Argo Rollouts (Canary) vs. Standard RollingUpdate:** Canary with Prometheus SLO gates catches production issues at 5–10% traffic before impacting all users.
