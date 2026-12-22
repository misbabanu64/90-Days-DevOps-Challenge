# Day 82: Interview Mode — Project Deep-Dive & Behavioral STAR Stories

## Overview
Day 82 focuses on **interview readiness** rather than provisioning new cloud infrastructure. This session is completely offline and incurs zero cloud charges. The goal is to prepare clear, structured explanations for flagship DevOps projects, craft behavioral stories using the **STAR** framework, and perform a quick safety audit on public GitHub repositories before entering the final 7-day Interview Sprint.

---

## Folder Structure
```text
Day-82-project-star/
├── README.md
├── project-defense.md
├── star-stories.md
└── screenshots/
```

---

## 1. The 8-Angle Project Deep-Dive Framework
Instead of just listing tools during an interview, structure a 3-minute project walkthrough across these eight angles:

| # | Angle | Key Question to Answer |
|---|---|---|
| 1 | **Business Requirement** | What problem did this solve (faster releases, zero-downtime, security compliance)? |
| 2 | **Architecture** | How does code and user traffic flow end to end from GitHub to production? |
| 3 | **Implementation** | What did you build (Terraform modules, GitHub Actions YAML, ArgoCD apps, Helm/Kustomize)? |
| 4 | **Security** | How did you enforce least privilege (OIDC, IRSA, RBAC, NetworkPolicies, Vault, Kyverno, Trivy)? |
| 5 | **Monitoring & SLOs** | How do you know it is healthy (Prometheus, Grafana, Loki, Alertmanager, burn-rate alerts)? |
| 6 | **Failure Modes** | What broke during testing, and how does the system recover from a bad deploy or node loss? |
| 7 | **Cost Awareness** | What are the biggest cost drivers (NAT Gateways, EKS nodes, log retention) and how did you control them? |
| 8 | **Trade-Offs** | What would you simplify for a 3-person startup, or upgrade for a 500-engineer enterprise? |

---

## 2. Drill 1: Flagship Project Defense Sheets
Full project defenses are documented in [`project-defense.md`](./project-defense.md), covering:
- **Project 1:** Automated AWS CI/CD Pipeline (CodePipeline, CodeBuild, Docker, IAM)
- **Project 2:** Production Kubernetes GitOps Platform (EKS/kind, Terraform, ArgoCD, Helm/Kustomize, Prometheus/Grafana/Loki, RBAC, NetworkPolicies, Trivy, Kyverno, Vault)

Each project includes:
- A concise **60-second executive pitch**
- A full **8-angle deep-dive table**
- **3 tough follow-up interview questions** with crisp 2-sentence answers

---

## 3. Drill 2: Five Behavioral STAR Stories
Full behavioral stories are documented in [`star-stories.md`](./star-stories.md), structured as **Situation → Task → Action → Result** (keeping Situation/Task under 25%, Action around 60%, and Result around 15%):

1. **Production Incident / High-Pressure Debugging:** Tracing and safely clearing a port `8089` conflict using `ss -tulnp` and graceful `kill -TERM`.
2. **Technical Disagreement / Trade-Off:** Balancing Trivy security scanning gates against CI/CD pipeline speed.
3. **Automation & Efficiency Win:** Replacing manual server deployments with AWS CodePipeline, Docker, and reusable Terraform modules.
4. **Mistake & Ownership:** Catching command/Git staging errors immediately and enforcing a `git status → add → commit → push` guardrail.
5. **Learning Fast Under Ambiguity:** Mastering GitOps, observability, and security tooling incrementally on a resource-constrained laptop.

---

## 4. GitHub Portfolio Audit & Safety Check
Before interviews, verify that public repositories have clean `README.md` files, architecture notes, and no real leaked secrets or active state files.

Commands used for the local offline audit:
```bash
cd ~/90-Days-DevOps-Challenge
find . -name "*.tfstate*" -o -name "*.pem" -o -name ".env"
grep -rnE "AKIA[0-9A-Z]{16}|ghp_[0-9A-Za-z]{36}" . --exclude-dir=.git || echo "No obvious keys/tokens found."
```

**Audit Note:**
- Local `.tfstate` files from earlier Terraform practice labs (Days 51–58) were identified locally. Keep real state files out of public production repositories and use remote state with locking for real workloads.
- The `grep` match in `Day-67-devsecops-scanning/README.md` is a dummy AWS access key (`AKIAIOSFODNN7ABCDEFG`) used strictly for Gitleaks demonstration—no real credentials are exposed.

---

## 5. Practice Interview Questions (Answer Out Loud)
1. Walk me through the most complex DevOps platform you have built from scratch. Why did you choose each component?
2. Tell me about a time a deployment went wrong. How did you detect it, roll it back, and communicate with stakeholders?
3. Describe a time you had to balance strict security requirements against developer velocity.
4. What is the hardest Kubernetes or Terraform bug you have ever debugged?
5. Tell me about a mistake you made in an infrastructure or CI/CD change. What guardrail did you add afterward?
6. If you joined our team tomorrow and saw deployments taking 45 minutes with frequent manual steps, what would you do in your first 30 days?

---

## 6. Three Questions to Ask the Hiring Manager
1. **On-Call Rotation:** How is the on-call rotation structured, and what does a typical incident escalation and postmortem look like?
2. **Deployment Frequency:** How frequently does the team deploy to production today, and what is the biggest bottleneck slowing down releases?
3. **Platform Roadmap:** What are the top 1–2 platform or reliability priorities the team wants this role to improve in the next 6 months?

---

## 7. Submission Checklist
- [x] `project-defense.md` covering all 8 angles for top 2 flagship projects
- [x] `star-stories.md` containing all 5 STAR behavioral stories
- [x] Local GitHub portfolio audit completed for secrets and `.tfstate` files
- [x] `README.md` created with full Day 82 summary and interview checklists
- [ ] Rehearse 3-minute project pitch and 2 STAR stories out loud with a timer

---

## Cleanup, Cost & Safety Note
- **Cloud Cost:** `$0.00` (100% offline session, no AWS resources created).
- **Screenshots:** No specific screenshot is mandated by the Day 82 assignment; deliverables are the Markdown documentation files and repository audit.
