# Day 86: CI/CD & DevSecOps Interview Sprint — Secure Pipelines & GitOps

**Objective:** Master CI/CD and DevSecOps technical interviews by reviewing the full end-to-end delivery flow, building and validating a hardened GitHub Actions pipeline blueprint locally, and rehearsing 6 production incident playbooks plus 10 timed spoken interview questions.  
**Cost & Safety:** Runs locally and offline with **zero AWS resources or cloud charges**.

---

## 1. End-to-End 8-Stage DevSecOps Pipeline Flow

```text
Developer
   │
   ▼
GitHub (PR / Push to main)
   │
   ▼
CI (Lint & Unit Tests)
   │
   ▼
Security Gates (Gitleaks Secret Scan + SonarQube SAST)
   │
   ▼
Build (Docker Image tagged with Immutable Git SHA)
   │
   ▼
Artifact Scan & Sign (Trivy CVE Scan + SBOM + Cosign Sign)
   │
   ▼
GitOps Deploy (ArgoCD Pull-based Reconciliation + Kyverno Verify)
   │
   ▼
Monitor (Prometheus Metrics, Grafana Dashboards, SLOs & Falco Runtime)
```

---

## 2. Core Revision Topics

- **CI Runners & Hardening:** GitHub Actions vs. Jenkins, ephemeral runners, least-privilege `permissions:`, pinned action versions/SHAs, and keyless **OIDC federation** to AWS (no static access keys).
- **Shift-Left Security Gates:** Secret scanning (**Gitleaks**), SAST & code quality (**SonarQube**), container & IaC scanning (**Trivy**), SBOM generation, and image signing (**Cosign**).
- **GitOps & Progressive Delivery:** Pull-based reconciliation with **ArgoCD**, Helm/Kustomize environment promotion, Blue/Green cutovers, metric-gated Canary rollouts, and instant `git revert` rollbacks.
- **Secrets & Runtime Guardrails:** **HashiCorp Vault** dynamic secrets, Kubernetes Admission Control (**Kyverno** verifying Cosign signatures), and runtime threat detection (**Falco**).

---

## 3. Practical Lab — Hardened DevSecOps Pipeline Blueprint

**File Path:** `.github/workflows/devsecops-ci.yml`

```yaml
name: DevSecOps CI Pipeline

on:
  pull_request:
    branches: ["main"]
  push:
    branches: ["main"]

permissions:
  contents: read
  id-token: write # Required for keyless OIDC auth to AWS/ECR

jobs:
  security-and-build:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout source
        uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Secret scan (Gitleaks)
        uses: gitleaks/gitleaks-action@v2

      - name: Build immutable image (Git SHA tag)
        run: docker build -t demo-app:${{ github.sha }} .

      - name: Vulnerability gate (Trivy)
        uses: aquasecurity/trivy-action@0.28.0
        with:
          image-ref: "demo-app:${{ github.sha }}"
          severity: "HIGH,CRITICAL"
          exit-code: "1"
          ignore-unfixed: true
```

### Local Verification & Output

```bash
python3 -c "import yaml; yaml.safe_load(open('.github/workflows/devsecops-ci.yml')); print('YAML valid')"
```

**Output:**
```text
YAML valid
```

*(Optional local Docker scans when Docker Engine is running)*:
```bash
docker run --rm -v "$(pwd):/repo" zricethezav/gitleaks:latest detect --source=/repo
docker run --rm -v "$(pwd):/repo" aquasec/trivy:latest config /repo
```

---

## 4. The 6 Essential CI/CD & DevSecOps Incident Playbooks

| Incident Scenario | First Checks | Safe Resolution |
| :--- | :--- | :--- |
| **Secret Committed to Git** | Identify exposed key scope & check CloudTrail/audit logs | Revoke/rotate credential immediately (deleting commit is not enough), enforce Gitleaks pre-commit & CI gate |
| **Bad Release Breaks Prod** | Check Grafana 5xx/latency + ArgoCD sync revision | Execute `git revert` on GitOps repo (or flip Blue/Green / abort Canary), verify SLO recovery, then debug |
| **CRITICAL CVE Blocks Build** | Inspect Trivy report: OS package vs. app library | Upgrade base image/dependency; if unpatched upstream, log time-bound exception with runtime Falco/NetworkPolicy controls |
| **Unsigned Image Rejected** | Check Kyverno admission event & CI Cosign step | Never disable Kyverno in prod; fix CI signing step and redeploy a verified, signed SHA-tagged artifact |
| **Flaky / Slow CI Pipeline** | Profile job durations & cache hit rates | Add dependency/Docker layer caching, run lint/security/tests in parallel jobs, and isolate flaky integration tests |
| **Manual Drift in Prod Cluster** | Check ArgoCD `OutOfSync` diff & audit logs | Let ArgoCD `selfHeal` revert unauthorized manual edits; restrict human `kubectl` write RBAC in prod |

---

## 5. High-Yield Interview Questions & Answers (90-Second Sprint)

1. **Walk through every stage of a production DevSecOps pipeline from `git push` to live traffic monitoring.**
   Developer pushes to GitHub → CI runs lint & unit tests → Gitleaks scans secrets & SonarQube checks code quality/SAST → Docker builds an immutable image tagged with the Git commit SHA → Trivy scans for CVEs, SBOM is generated, and Cosign signs the image → ArgoCD pulls and deploys to Kubernetes (verified by Kyverno) → Prometheus/Grafana monitor SLOs and Falco watches runtime behavior.

2. **Compare GitHub Actions and Jenkins — when would an enterprise choose one over the other?**
   GitHub Actions is SaaS-first, low maintenance, and ideal for cloud-native teams using GitHub with ephemeral runners. Jenkins is self-hosted and highly customizable, often chosen by enterprises with strict on-prem compliance or complex legacy pipelines.

3. **How does GitHub Actions OIDC authentication to AWS work, and why does it eliminate long-lived IAM access keys?**
   GitHub issues a short-lived signed JWT (`id-token: write`). AWS IAM trusts GitHub's OIDC provider, verifies the token claims (repo/branch), and returns temporary STS credentials. No static `AWS_ACCESS_KEY_ID` or secret key ever needs to be stored in GitHub Secrets.

4. **Why is pull-based GitOps (ArgoCD) safer than push-based deployments (`kubectl apply` from CI)?**
   With pull-based GitOps, cluster credentials never leave the cluster, CI doesn't need direct Kubernetes admin access, manual drift is automatically reverted via `selfHeal`, and Git history serves as a complete audit trail with easy `git revert` rollbacks.

5. **What is the difference between Gitleaks, SonarQube, Trivy, and Falco — which layer does each protect?**
   - **Gitleaks:** Secrets in Git repositories and commits.
   - **SonarQube:** Source code quality, bugs, and SAST vulnerabilities.
   - **Trivy:** Container images, OS packages, libraries, and IaC misconfigurations.
   - **Falco:** Runtime threat detection inside live Kubernetes pods/nodes.

6. **Why should container images be tagged with immutable Git commit SHAs instead of `:latest`?**
   `:latest` is mutable—it can point to different binaries at different times, breaking reproducibility, debugging, and rollbacks. A Git SHA tag uniquely and permanently maps the running image to its exact source code commit.

7. **How do SBOMs, Cosign image signing, and Kyverno admission control work together?**
   The **SBOM** lists every package/dependency inside the image for traceability. **Cosign** cryptographically signs the image after scanning. **Kyverno** acts as a Kubernetes admission controller that verifies the Cosign signature and blocks any unsigned or tampered image from running.

8. **How does HashiCorp Vault deliver secrets to Kubernetes Pods without storing plain-text credentials in Git?**
   Vault authenticates Pods using Kubernetes Service Accounts and dynamically injects short-lived secrets into memory or files at runtime (via Vault Agent Injector or External Secrets Operator). No plaintext secrets ever enter Git.

9. **A developer complains that Trivy and SonarQube gates are slowing down urgent hotfixes. How do you balance security with delivery speed?**
   Keep non-negotiable gates (secret scanning and critical fixed CVEs) mandatory. Speed up feedback using dependency/Docker layer caching and parallel jobs. For unpatched upstream CVEs during urgent hotfixes, allow a time-bound, documented exception paired with compensating runtime controls (Falco, NetworkPolicies).

10. **Explain how you design an automated rollback if post-deployment health checks or Prometheus SLOs degrade.**
    Use progressive delivery (e.g., Argo Rollouts Canary or Blue/Green). Define an AnalysisTemplate querying Prometheus SLOs (such as 5xx error rate or p95 latency). If metrics breach thresholds or readiness probes fail, the rollout controller automatically aborts the update and shifts 100% of traffic back to the previous stable revision.

---

## 6. Folder Structure

```text
Day-86-cicd-devsecops-sprint/
├── .github/
│   └── workflows/
│       └── devsecops-ci.yml
├── screenshots/
│   └── 01-yaml-valid.png
└── README.md
```

---

## 7. Submission Checklist

- [x] Created `.github/workflows/devsecops-ci.yml`
- [x] Validated workflow YAML syntax locally (`YAML valid`)
- [x] Captured clean output screenshot (`screenshots/01-yaml-valid.png`)
- [x] Documented 8-stage pipeline diagram
- [x] Documented 6 Incident Playbooks & 10 Interview Q&As
- [ ] Rehearse all 6 playbooks & 10 questions out loud (90-second timer)
- [ ] Rehearse Project 1 (AWS CI/CD) & Project 12 (Supply-Chain Security) in under 3 minutes each

> *Shift left. Sign every build. Deliver with zero trust.*
