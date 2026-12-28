# Day 88 — Full Mock Technical Interview Scorecard

## 1. 90-Minute Mock Interview Structure
- **Round 1 (15 min) — Intro + Flagship Project Pitch:** Covered AWS/DevOps projects (90 Days DevOps Challenge, EKS/Terraform/CI-CD pipelines), architecture, security, and failure modes.
- **Round 2 (20 min) — Rapid-Fire Cross-Domain Q&A:** Answered 10 questions across Linux, AWS, Kubernetes, Terraform, CI/CD, and Monitoring (max 90 sec each).
- **Round 3 (25 min) — Live Production Incident Triage:** Walked through first 10 minutes for HTTP 502/504 checkout errors (18%), Pod Exit Code 137 (OOMKilled), and RDS CPU at 95%.
- **Round 4 (30 min) — Mini System Design Whiteboard:** Designed a secure, multi-environment AWS + EKS delivery platform for 15 microservices with zero-downtime rollouts, centralized logs/metrics, and RTO < 30 minutes.

## 2. Honest Self-Scoring Rubric (1 = Weak, 5 = Hire-Ready)

| Evaluation Dimension | Score (1-5) | Notes |
| --- | --- | --- |
| **Technical Depth** | 3 / 5 | Solid hands-on understanding of Terraform, Docker, K8s, and AWS; need deeper recall of exact flags and internals (etcd, eBPF, OIDC). |
| **Troubleshooting Order** | 4 / 5 | Followed structured debugging order: metrics -> recent deploys -> logs/events -> mitigate root cause. |
| **Trade-Off Awareness** | 3 / 5 | Good awareness of cost and Free Tier limits; practicing explaining HA vs. cost trade-offs clearly. |
| **Communication** | 3 / 5 | Clear structure, but need more timed spoken practice to keep answers concise under 90 seconds. |

## 3. Top 3 Weak Spots to Drill on Day 89
1. **Explaining internals concisely:** Practice 60–90 second answers for IRSA/IAM, OIDC, and Terraform state locking without hesitation.
2. **Exit Code 137 + RDS CPU triage speed:** Memorize the exact first commands (`kubectl top pods`, `kubectl describe pod`, RDS Performance Insights / active queries) for the first 10 minutes.
3. **Timed spoken fluency:** Record 3-minute flagship project pitches out loud to reduce pauses and filler words.

## 4. Two Follow-Up Questions I Struggled With (Crisp 3-Bullet Answers)

### Q1: Why can a Pod pass Trivy and Kyverno at deploy time yet still trigger a Falco alert in production?
- **Static vs. runtime:** Trivy scans container images for known CVEs and Kyverno enforces YAML/admission policies *before* the Pod runs.
- **Zero-days & behavior:** Neither tool sees what happens inside the running container (e.g., unexpected shell spawns, reading `/etc/shadow`, or outbound reverse shells).
- **Falco's role:** Falco monitors Linux syscalls at runtime via eBPF/kernel module and alerts on suspicious live behavior after deployment.

### Q2: How do you rotate a leaked database password in production with minimal downtime?
- **Dual-credentials / Vault:** Create a new DB password (or enable Vault/AWS Secrets Manager automatic rotation with alternating users) so old and new credentials briefly work together.
- **Rolling restart:** Update the secret in AWS Secrets Manager / HashiCorp Vault, sync it to Kubernetes, and perform a rolling restart of app Pods so connections drain gracefully.
- **Revoke & verify:** Monitor error rates and logs; once all Pods use the new credential, immediately revoke the old password and audit access logs.
