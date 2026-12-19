# Enterprise CI/CD & GitOps Pipeline Design (30 Microservices on Amazon EKS)

## 1. End-to-End Architecture Flow
Developer -> GitHub PR -> CI Pipeline (Gitleaks + Unit Tests + SonarQube) -> Build (Immutable Git SHA Tag) -> Trivy Scan + SBOM + Cosign Sign -> Push to Amazon ECR (via OIDC) -> Update GitOps Config Repo (dev overlay) -> ArgoCD Syncs EKS -> Kyverno Verifies Image Signature -> Promote to Staging/Prod via PR + Approval Gate -> Prometheus Monitors SLOs

## 2. How We Prevent Vulnerable Code from Shipping (Shift-Left & Admission Control)
- **Secret Scanning (Gitleaks):** Runs on every PR to block hardcoded API keys, tokens, or credentials before merge. Exposed secrets are immediately revoked and rotated.
- **SAST & Quality Gate (SonarQube):** Blocks PRs with critical bugs, security vulnerabilities, or low test coverage.
- **Immutable Build Tags:** Images are tagged with the exact Git commit SHA (`<service>:<git-sha>`), never `:latest`.
- **Container & Dependency Scanning (Trivy):** Fails the build (`exit-code: 1`) on `CRITICAL` or `HIGH` CVEs.
- **Supply-Chain Integrity (SBOM & Cosign):** Generates an SBOM for auditability and signs the image with Cosign using keyless OIDC before pushing to ECR.
- **Zero Static Cloud Keys:** GitHub Actions authenticates to AWS ECR using **OIDC federation** (short-lived IAM role credentials) instead of static access keys.
- **Admission Control (Kyverno on EKS):** Verifies the Cosign signature and blocks unsigned or unauthorized images at runtime before pods can schedule.

## 3. Environment Promotion (Dev -> Staging -> Prod)
- **Repo Separation:** Application source code lives in service repos; Kubernetes manifests (Kustomize/Helm overlays) live in a dedicated **GitOps config repo**.
- **Automated Dev Deployment:** After CI passes on `main`, the pipeline updates the `dev` overlay image tag in the GitOps repo. ArgoCD detects the change and pulls/syncs it into the EKS `dev` namespace.
- **PR-Based Promotion:** Promoting the exact same tested SHA to `staging` and then `prod` happens via Pull Request in the GitOps repo with required code owner reviews, automated smoke tests, and approval gates.
- **Drift Prevention:** ArgoCD runs with `selfHeal: true` and human write RBAC is locked down in production, automatically reverting unauthorized manual `kubectl edit` changes.

## 4. Rolling Back a Bad Release in Under 2 Minutes
- **GitOps Revert (Primary):** Run `git revert` on the offending commit in the GitOps repo (or rollback via ArgoCD UI/CLI). ArgoCD reconciles EKS back to the previous known-good immutable image SHA without causing configuration drift.
- **Progressive Delivery (Argo Rollouts + Prometheus):** Production deployments use Canary or Blue/Green strategies. If Prometheus detects SLO breaches (e.g., error rate spike or high p99 latency), Argo Rollouts automatically aborts the rollout and shifts 100% of traffic back to the stable ReplicaSet within seconds.
