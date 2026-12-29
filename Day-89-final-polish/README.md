# Day 89 — Behavioral Mastery & Final Gap Closure

**Assignment:** Weak-Spot Elimination, Ownership Stories & Hiring-Manager Round Prep  
**Mode:** 100% Offline & Local (Zero AWS Resources / Zero Cloud Charges)

## Objective
Close the exact technical gaps exposed during the Day 88 mock interview, sharpen behavioral and leadership storytelling (STAR+L) for hiring-manager rounds, and prepare high-signal questions to ask interviewers.

---

## 1. Sprint Plan & Focus Areas
| Focus Area | Time Allocation | Goal |
| :--- | :--- | :--- |
| **Targeted Gap Closure** | 60 min | Re-drill only the top 3–5 weak spots from Day 88 `scorecard.md` (no new tools). |
| **Behavioral & Ownership Mastery** | 60 min | Refine 6 high-impact STAR+L stories covering outages, automation, trade-offs, and mistakes. |
| **Hiring-Manager & Bar-Raiser Round** | 45 min | Practice open-ended culture, on-call, and 30-60-90 day onboarding questions concisely. |
| **Reverse-Interview Prep** | 15 min | Finalize 5 thoughtful questions to ask engineers and hiring managers. |

---

## 2. Folder Structure
```text
Day-89-final-polish/
├── README.md
├── gap-closure.md
├── star-matrix.md
└── onboarding-plan.md
```

---

## 3. Practical Drill 1 — Targeted Weak-Spot Closure (3-Pass Fix)
For each of the top 3 weakest topics from Day 88:
1. **Pass 1 (Write):** Crisp 5-line plain-English explanation.
2. **Pass 2 (Command / Architecture):** Exact 2–3 CLI commands or architecture steps executed first in production.
3. **Pass 3 (Speak):** Explain out loud in under 60 seconds without notes.

### Summary of Covered Topics (`gap-closure.md`)
1. **Kubernetes DNS Debugging**
   - `kubectl get pods -n kube-system -l k8s-app=kube-dns`
   - `kubectl get svc,endpoints -n <namespace>`
   - `kubectl run dns-test --rm -it --image=busybox -- nslookup <service-name>`
2. **Terraform `moved` Blocks**
   - Safely rename/refactor resources into modules without destroying live infrastructure.
   - Verify with `terraform plan` and `terraform apply`.
3. **AWS NAT Gateway Cost Optimization**
   - Avoid unnecessary per-GB NAT charges for S3/DynamoDB traffic using free VPC Gateway Endpoints.
   - Audit with `aws ec2 describe-nat-gateways` and `aws ec2 describe-vpc-endpoints`.

---

## 4. Practical Drill 2 — 6-Story Behavioral Matrix (STAR+L)
Mapped in `star-matrix.md` to adapt 6 real experiences to almost any behavioral prompt:

| Story Theme | Common Interview Prompt | Signal Looked For | Story Summary (STAR+L) |
| :--- | :--- | :--- | :--- |
| **1. Production Incident** | "Tell me about a high-pressure outage you debugged." | Calm triage, evidence-first debugging, fast mitigation | Debugged `ImagePullBackOff`, `CrashLoopBackOff`, and service selector mismatch using pod events, logs, and endpoints. Restored traffic and documented a troubleshooting checklist. |
| **2. Automation Win** | "Describe a manual process you eliminated." | IaC/CI/CD craftsmanship, reduced human error | Built automated CI/CD pipelines with AWS CodePipeline, Jenkins, and Docker to replace repetitive manual builds and deployments. |
| **3. Technical Disagreement** | "Tell me about a time you disagreed with a peer or lead." | Data-driven trade-offs, disagree-and-commit maturity | Balanced speed vs. strict cleanup/version-control practices by showing evidence of rework risks and agreeing on automated checks. |
| **4. Mistake & Guardrail** | "Tell me about a mistake you made in infra or deployment." | Zero defensiveness, ownership, systemic guardrail | Caught `terraform.tfstate` tracked in Git, untracked safely with `git rm --cached`, scanned for secrets, and enforced `.gitignore` + pre-push hygiene. |
| **5. Security vs. Speed** | "How do you handle a team bypassing security gates?" | Pragmatic risk balancing, shift-left enablement | Enforced MFA, billing alerts, IAM least privilege, and immediate cleanup habits so security runs smoothly without slowing labs down. |
| **6. Fast Learning** | "Tell me about a complex tool you mastered quickly." | Self-directed learning, local lab validation, documentation | Built hands-on fluency across Docker, Kubernetes (`kind`), Terraform, and AWS through the 90-Day DevOps Challenge with daily documented labs. |

---

## 5. 30-60-90 Day Onboarding Pitch (`onboarding-plan.md`)
- **Days 1–30 (Learn & Observe):** Shadow on-call rotations, map existing CI/CD pipelines, Kubernetes clusters, and cloud architecture, and read runbooks and recent postmortems without rushing risky changes.
- **Days 1–30 (Quick Wins):** Fix low-risk documentation gaps, clean up noisy or outdated alerts, and handle routine tickets to build trust with the team.
- **Days 31–60 (Automate & Stabilize):** Take ownership of one recurring manual deployment or infrastructure task and automate it with IaC or CI/CD while improving test and rollback checks.
- **Days 31–60 (Reliability & Hygiene):** Help tighten secret management, cost visibility, and basic monitoring dashboards around SLOs or error budgets.
- **Days 61–90 (Own & Scale):** Independently own a service or platform workflow end to end, lead a blameless postmortem when needed, and propose clear roadmap improvements for the next quarter.

---

## 6. High-Signal Questions to Ask the Interviewer
- **For Senior Engineers:** "What is the biggest operational pain point or source of on-call noise for the platform team right now?"
- **For Hiring Managers:** "What would make someone wildly successful in this DevOps role in their first 90 days?"
- **For Security / SRE Leads:** "How does the team balance shipping speed with reliability—do you use SLOs, error budgets, or blameless postmortems?"
- **For Architecture Rounds:** "How mature is your current IaC and GitOps adoption, and what migrations are planned over the next 6–12 months?"

---

## 7. Spoken Sprint Practice Questions (2-Minute Timer)
1. Walk me through your background and why you are focused on DevOps / Cloud / SRE engineering.
2. Tell me about a time a deployment or infrastructure change broke something—how did you recover and prevent it from happening again?
3. How do you prioritize an urgent production alert, a developer blocked on CI/CD, and a scheduled Terraform upgrade at the same time?
4. Describe a time you had to explain a complex infrastructure trade-off (cost, security, or availability) to a non-technical stakeholder.
5. What does a healthy on-call and blameless postmortem culture look like to you?
6. If you joined our team next Monday and saw frequent manual deployments and noisy alerts, what would your 30-60-90 day plan look like?
7. What is one technical skill or architecture area you are actively sharpening right now?
8. Why are you interested in our company and this specific platform team?

---

## 8. Submission Checklist & Safety Note
- [x] `Day-89-final-polish/gap-closure.md` completed with 3-Pass Fix for top 3 weak spots.
- [x] `Day-89-final-polish/star-matrix.md` completed with 6 STAR+L behavioral stories.
- [x] `Day-89-final-polish/onboarding-plan.md` completed with 5 bullet points.
- [ ] Rehearse at least 4 behavioral questions and the 60-second "Tell me about yourself" intro out loud.
- [ ] Verify interview desk setup (camera, mic, stable internet, clean terminal/whiteboard tab, water).

> **Cost & Safety Note:** This session runs 100% offline—zero AWS resources created and zero cloud charges incurred. Get proper rest before Day 90.
