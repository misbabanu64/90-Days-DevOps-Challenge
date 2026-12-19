# Day 79: Interview Mode — CI/CD, GitOps & DevSecOps Pipeline Scenarios

**Assignment:** Secure Delivery Architecture, Rollbacks & Supply-Chain Defense  
**Mode:** 100% Offline (Zero AWS resources, zero cloud charges)

---

## 📁 Files in This Directory

| File | Description |
| :--- | :--- |
| `hardened-pipeline.yml` | Hardened GitHub Actions CI workflow fixing all 5 flaws from Scenario Drill 1 |
| `pipeline-design.md` | Enterprise CI/CD & GitOps architecture walkthrough for 30 microservices on Amazon EKS |
| `README.md` | Full Day 79 documentation, interview explanations, failure scenarios, and Q&A |

---

## ✅ Submission Checklist Status

1. **Submit `hardened-pipeline.yml`** fixing all five flaws from Scenario Drill 1 — **Done**
2. **Submit `pipeline-design.md`** covering the 30-microservice EKS CI/CD + GitOps architecture, environment promotion, and rollback strategy — **Done**
3. **Explain why tagging container images with `:latest` is an anti-pattern** in Kubernetes and GitOps — **Covered below**
4. **Explain how OIDC authentication eliminates long-lived AWS credentials** in GitHub Actions — **Covered below**
5. **Rehearse explaining Project 1 (AWS CI/CD) or Project 2 (EKS GitOps) end to end in under 3 minutes** — **Guide included below**

---

## 1. Scenario Drill 1 Summary — 5 Flaws Fixed in `hardened-pipeline.yml`

1. **Overly Broad Trigger (`on: [push]`):** Restricted to protected `main` branch merges and version tags (`v*.*.*`).
2. **Missing Permissions & Unpinned Actions:** Added explicit least-privilege `permissions:` (`contents: read`, `id-token: write`) and pinned third-party Actions to immutable commit SHAs instead of `@main`.
3. **Mutable `:latest` Tag:** Replaced `myapp:latest` with immutable Git commit SHA (`${{ github.sha }}`) for full traceability and reliable rollbacks.
4. **Missing Shift-Left Security Gates:** Added **Gitleaks** (secret scanning), **Trivy** (container vulnerability scanning with `exit-code: 1`), and **Cosign** (keyless image signing).
5. **Static Credentials & Push-Based Deploy:** Removed static `DOCKER_PASS` and `PROD_KUBECONFIG` / `kubectl apply`; replaced with **AWS OIDC** authentication and **pull-based GitOps** (updating the GitOps config repo for ArgoCD to sync).

---

## 2. Why Tagging Images with `:latest` Is an Anti-Pattern

- **Zero Traceability:** You cannot tell which exact Git commit or code version is currently running in production.
- **Broken Rollbacks:** Pushing a new `:latest` image overwrites the previous reference, making fast, deterministic rollbacks impossible.
- **GitOps Drift & Caching Issues:** ArgoCD and Kubernetes look at manifest changes. If the tag stays `:latest`, changing the image won't trigger a new sync cleanly, and nodes with `imagePullPolicy: IfNotPresent` may run stale cached layers.
- **Inconsistent Environments:** Dev, staging, and prod can silently pull different images under the same `:latest` tag.
- **Fix:** Always tag container images with an **immutable Git commit SHA** (e.g., `myapp:a1b2c3d4`) and promote that exact SHA across environments.

---

## 3. How GitHub Actions OIDC Eliminates Long-Lived AWS Credentials

1. **No Static Keys in GitHub Secrets:** Traditional `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` never expire automatically and create a major breach risk if leaked.
2. **Short-Lived Token Exchange:**
   - GitHub Actions requests a signed **JWT (OIDC token)** from GitHub's identity provider (`id-token: write`).
   - The job sends this JWT to **AWS STS (`AssumeRoleWithWebIdentity`)**.
   - AWS verifies the token's signature, repository, branch, and environment against the IAM Role's **Trust Policy**.
   - If valid, AWS returns **temporary, short-lived credentials** (valid only for the duration of the job, e.g., 15–60 minutes).
3. **Result:** Zero credential rotation overhead, strict repo/branch scoping, and eliminated static secret leakage risk.

---

## 4. CI/CD & GitOps Failure Scenarios Quick-Reference

| Interview Scenario | Strong Engineering Response |
| :--- | :--- |
| **Bad release breaks prod after merge** | Trigger immediate rollback (`git revert` on GitOps repo for ArgoCD, or flip Blue/Green selector / abort Argo Rollout), verify SLO recovery, then investigate root cause. |
| **Secret leaked in a pull request** | Gitleaks blocks the PR; immediately revoke/rotate the exposed credential (never rely on deleting the commit), audit access logs, and add pre-commit hooks. |
| **Trivy flags a CRITICAL CVE in base image** | Fail the CI gate (`--exit-code 1`), upgrade base image or patch dependency; if no upstream fix exists, document a time-bound exception with compensating runtime controls. |
| **Engineer ran manual `kubectl edit` in prod** | ArgoCD detects out-of-sync drift and reverts it automatically (`selfHeal: true`); lock down human write RBAC in production namespaces. |

---

## 5. Interview Questions & Strong Answers (For Out-Loud Practice)

### Q1. Why is pull-based GitOps (ArgoCD) more secure than push-based CI/CD (`kubectl apply`)?
In push-based CI/CD, GitHub Actions must hold a cluster-admin `kubeconfig` and have direct network access to the EKS API server. In pull-based GitOps, the CI server only pushes an image tag update to a Git repo; ArgoCD runs *inside* the cluster, pulls the desired state from Git, and reconciles it. No cluster credentials ever leave Kubernetes.

### Q2. Walk through every security gate between `git push` and production EKS deployment.
1. Pre-commit / PR secret scan (**Gitleaks**)
2. Unit tests & SAST / quality gate (**SonarQube**)
3. Build with immutable Git **SHA tag**
4. Container vulnerability scan (**Trivy**) failing on `CRITICAL`/`HIGH`
5. Generate **SBOM** & sign image with **Cosign**
6. Push to **Amazon ECR** using **OIDC** (no static keys)
7. Update GitOps repo overlay -> **ArgoCD** syncs
8. **Kyverno** admission controller verifies Cosign signature before pods schedule
9. PR + approval gate for `staging` -> `prod` promotion + **Prometheus** SLO monitoring

### Q3. How does GitHub Actions OIDC to AWS work under the hood?
GitHub issues a short-lived signed JWT containing claims (repo, branch, workflow). AWS IAM trusts GitHub's OIDC provider. AWS STS validates the JWT against the IAM Role trust policy and issues temporary session credentials—no long-lived AWS keys stored anywhere.

### Q4. How do you roll back a bad deployment in GitOps without causing drift?
Never run `kubectl edit` or `kubectl rollout undo` manually. Always run `git revert` on the offending commit in the GitOps config repo. ArgoCD detects the new desired state and cleanly reconciles EKS back to the previous known-good image SHA.

### Q5. Difference between SAST (SonarQube), SCA/Container Scanning (Trivy), and Secret Scanning (Gitleaks)?
- **Secret Scanning (Gitleaks):** Finds hardcoded passwords, API keys, tokens, and private keys in code/commits.
- **SAST (SonarQube):** Analyzes your *own source code* statically for security flaws, bugs, and code smells.
- **SCA / Container Scanning (Trivy):** Scans *third-party dependencies, OS packages, and container layers* for known CVEs.

### Q6. How do you prevent a compromised third-party GitHub Action from stealing CI secrets?
Pin every third-party Action to an **immutable full commit SHA** (not `@main` or `@v4`), enforce minimal workflow `permissions:`, avoid passing unnecessary secrets to untrusted steps, and periodically review Action updates via Dependabot/Renovate.

---

## 6. Under-3-Minute Project Walkthrough Template (Rehearsal Script)

Use this structure out loud for **Project 1 (AWS CI/CD)** or **Project 2 (EKS GitOps)**:
1. **Context (20s):** What the app is, team/scale, and why security + fast rollback mattered.
2. **CI Pipeline (45s):** PR checks (Gitleaks, tests, SonarQube), SHA-tagged build, Trivy scan, Cosign signing, OIDC push to ECR.
3. **CD / GitOps (45s):** Repo separation, ArgoCD pull-based sync to EKS, Kyverno signature check, PR-based promotion (`dev -> staging -> prod`).
4. **Reliability & Rollback (30s):** Prometheus SLO monitoring, automated Argo Rollouts abort / `git revert` rollback in under 2 minutes, `selfHeal: true` drift protection.
5. **Impact (20s):** Zero static cloud keys, zero unverified images in prod, fast repeatable releases.

---

## 7. Cleanup, Cost & Safety Note

- This session is **100% offline**—no AWS resources created, no cloud charges incurred.
- Never commit real `kubeconfig` files, Docker Hub passwords, or AWS credentials to GitHub workflows or public repositories.
