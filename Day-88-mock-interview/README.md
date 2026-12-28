# DevOps Winter Arc — Day 88: Full Mock Technical Interview & Portfolio Audit

**Assignment:** 90-Minute End-to-End Simulation, Self-Scoring & GitHub Polish  
**Mode:** 100% Offline / Local (Zero AWS Resources & Zero Cloud Charges)

---

## 1. Objective

Simulate a realistic **90-minute senior DevOps technical interview** under strict time limits—combining rapid-fire fundamentals, live production incident triage, mini system design, and flagship project defense—then score performance honestly in `scorecard.md` and audit/polish the resume and GitHub portfolio in `portfolio-audit.md`.

---

## 2. Repository Structure

```text
Day-88-mock-interview/
├── README.md            # Complete Day 88 documentation & summary
├── scorecard.md         # 90-minute simulation self-scores, weak spots & Q&A notes
└── portfolio-audit.md   # Hygiene check, remediation, resume bullets & pinned repos
```

---

## 3. The 90-Minute Full Mock Interview Structure

| Round | Time | Focus Area | Pass Standard |
| :--- | :--- | :--- | :--- |
| **Round 1** | 15 min | Intro + Flagship Project Pitch | Clear 3-minute walkthrough covering business goal, architecture, security, and failure modes |
| **Round 2** | 20 min | Rapid-Fire Cross-Domain Q&A | Direct, accurate 60–90 second answers across Linux, AWS, K8s, Terraform, CI/CD, and Monitoring |
| **Round 3** | 25 min | Live Production Incident Triage | Calm, structured debugging order (`metrics -> recent deploys -> logs/events -> mitigate root cause`) |
| **Round 4** | 30 min | Mini System Design Whiteboard | Clarify requirements first, draw clean flow, state trade-offs, HA, security, DR, and cost controls |

### Mock Interview Prompt Pack
- **Round 3 (Live Incident Prompt):** *"Immediately after a Friday afternoon release, checkout error rates jump to 18% (HTTP 502/504), Kubernetes Pods are restarting with Exit Code 137, and RDS CPU hits 95%. Walk me through your first 10 minutes as the on-call DevOps engineer."*
- **Round 4 (Mini System Design Prompt):** *"Design a secure, multi-environment AWS + Kubernetes delivery platform for 15 microservices with zero-downtime rollouts, centralized logging/metrics, and an RTO under 30 minutes."*
- **Self-Correction Rule:** Never pause the timer to look up an answer. If stuck, say out loud: *"I would verify the exact flag in the docs, but conceptually here is how I approach it..."*

---

## 4. Cross-Domain Rapid-Fire Questions (Round 2 Bank)

All 10 questions answered out loud (max 90 seconds each):

1. A developer pushes code to GitHub—trace every single step until a user's HTTPS request reaches the new container in Amazon EKS.
2. How do Kubernetes `NetworkPolicies`, AWS Security Groups, and IAM/IRSA each protect different layers of an EKS workload?
3. A Terraform `apply` fails halfway through creating a VPC and EKS cluster. What happens to the state file, and how do you recover safely?
4. Your Linux node has 40% free disk space in `df -h`, yet containers fail to write logs. What two things do you check next?
5. Why can a Pod pass all Trivy and Kyverno checks at deploy time yet still trigger a Falco alert in production?
6. Compare Prometheus metrics, Loki logs, and OpenTelemetry traces—which one do you open first during a 504 timeout outage?
7. What is the difference between a Blue/Green rollback, a GitOps `git revert`, and a Kubernetes `kubectl rollout undo`?
8. How do you rotate a leaked database password in production with minimal downtime using HashiCorp Vault or AWS Secrets Manager?
9. Your AWS bill doubled after launching a new EKS cluster. Name the top three line items you audit first.
10. If you had to onboard a junior engineer to your DevOps platform in one week, which three runbooks or docs would you hand them first?

---

## 5. Self-Scoring Rubric Summary

Scores are recorded honestly from **1 (Weak)** to **5 (Hire-Ready)** in [`scorecard.md`](./scorecard.md):

| Evaluation Dimension | Score | Focus |
| :--- | :---: | :--- |
| **Technical Depth** | 3 / 5 | Explains why tools work (OIDC, etcd, state locking, eBPF) |
| **Troubleshooting Order** | 4 / 5 | Checks Golden Signals, recent changes, and events before guessing |
| **Trade-Off Awareness** | 3 / 5 | Proactively weighs cost, complexity, security, and velocity |
| **Communication** | 3 / 5 | Structured, concise, calm under follow-up challenges |

---

## 6. Local Repository Hygiene Check & Remediation

### Commands Executed
```bash
# 1. Check local repo for secrets, env, key, or Terraform state files
find . -maxdepth 4 \( -name "*.tfstate*" -o -name ".env" -o -name "*.pem" \)

# 2. Verify which sensitive files are actually tracked by Git
git ls-files | grep -E "\.tfstate|\.env$|\.pem$"

# 3. Verify root README documentation exists
ls -la README.md
```

*(Note: The optional Docker `gitleaks` container scan was skipped to keep local CPU/RAM usage safe on a lightweight laptop.)*

### Audit Findings
- **Root `README.md`:** Confirmed present (`6325` bytes).
- **Local-only files detected (not tracked by Git):** `./Day-33/.env` and Terraform state/backup files in Days 51, 53–58, and 85.
- **Tracked state files detected (2 files):**
  - `Day-52-Terraform-variables/terraform.tfstate`
  - `Day-52-Terraform-variables/terraform.tfstate.backup`

### Remediation Applied
Removed both tracked state files from Git tracking while keeping local copies intact:
```bash
git rm --cached Day-52-Terraform-variables/terraform.tfstate Day-52-Terraform-variables/terraform.tfstate.backup
```

Full resume bullet upgrades (Action + Tool + Measurable Impact) and pinned GitHub repo plans are documented in [`portfolio-audit.md`](./portfolio-audit.md).

---

## 7. Submission Checklist

- [x] Complete the 90-minute timed mock interview simulation structure.
- [x] Create `Day-88-mock-interview/scorecard.md` with 1–5 scores across all four rubric dimensions and top 3 weak spots to drill on Day 89.
- [x] Create `Day-88-mock-interview/portfolio-audit.md` confirming resume bullet upgrades and local state-file/secret hygiene checks.
- [x] Document two challenging follow-up questions with crisp 3-bullet answers in `scorecard.md`.
- [x] Untrack accidentally committed Terraform state files (`Day-52-Terraform-variables`).

---

## 8. Cleanup, Cost & Safety Note

- **Cost:** `$0.00` — runs 100% locally and offline with zero AWS resources created.
- **Safety:** Never commit personal phone numbers, private SSH keys (`.pem`), `.env` secrets, `.tfstate` files, or real client data to public GitHub repositories.
- **Git Push Reminder:** Only stage `Day-88-mock-interview/` (avoid `git add .`) before committing and pushing.
