# 🏁 Day 90: Grand Finale — Final Readiness, Cheat Sheet & Career Launch Plan

| Field | Details |
| :--- | :--- |
| **Repository** | `90-Days-DevOps-Challenge` |
| **Folder** | `day90-launch-kit/` |
| **Author** | Misba Banu (`misbabanu64`) |
| **Date** | December 30, 2026 |
| **Environment** | 100% offline (Ubuntu WSL2), zero cloud charges |

---

## 📑 Table of Contents

1. [Objective](#-objective)
2. [Folder Structure](#-folder-structure)
3. [90-Day Mastery Audit](#-1-90-day-mastery-audit)
4. [War-Room Cheat Sheet](#-2-war-room-cheat-sheet)
5. [Interview-Day Playbook](#-3-interview-day-playbook)
6. [30-Day Career Launch Plan](#-4-30-day-career-launch-plan)
7. [Capstone Questions](#-5-capstone-questions)
8. [Completion Checklist](#-6-completion-checklist)
9. [Screenshots](#-7-screenshots)
10. [Cleanup, Cost & Safety](#-8-cleanup-cost--safety)

---

## 🎯 Objective

Complete the 90-day DevOps Winter Arc by:

- Verifying mastery across all six curriculum pillars
- Compiling a one-page CLI and troubleshooting cheat sheet
- Locking in an interview-day playbook
- Launching a 30-day job application and mock interview routine

---

## 📂 Folder Structure

```text
day90-launch-kit/
├── README.md
├── war-room-cheatsheet.md
├── launch-plan.md
└── screenshots/
    ├── 01-war-room-cheatsheet.png
    ├── 02-launch-plan.png
    └── 03-cleanup-safety-check.png
```

---

## 🧠 1. 90-Day Mastery Audit

For every pillar, the goal is to explain both the **architecture** and the **top failure mode**.

| # | Pillar | Tools & Concepts | Interview-Ready Proof |
| :-- | :--- | :--- | :--- |
| 1 | **Linux, Git & Containers** | Process/disk/inode triage, `ss`, multi-stage Dockerfiles, non-root containers | Debug a slow or full Linux node in 60s and harden a Dockerfile |
| 2 | **Cloud & IaC** | AWS VPC/IAM/ALB/RDS/EKS, Terraform modules, state locking, drift, `moved` | Architect Multi-AZ networks and refactor Terraform without destroy |
| 3 | **Kubernetes & GitOps** | Control plane, Deployments/StatefulSets, probes, Ingress, Argo CD, Blue/Green, Canary | Triage common failure states and explain GitOps rollbacks |
| 4 | **Observability & SRE** | Prometheus, Grafana, Loki, Alertmanager, OpenTelemetry, Golden Signals, SLO burn rates | Correlate metrics, logs and traces using `trace_id` |
| 5 | **DevSecOps & DR** | Gitleaks, Trivy, RBAC, NetworkPolicies, Kyverno, Falco, Vault, Ansible, RTO/RPO drills | Design Defense-in-Depth pipelines and timed restore runbooks |
| 6 | **System Design & STAR** | 10-step whiteboard framework, trade-offs, 6 STAR+L stories, 8-angle project pitch | Lead a 45-minute architecture discussion and defend decisions |

---

## ⚔️ 2. War-Room Cheat Sheet

A 5-minute review before any interview.

### 🐧 Linux 60-Second Triage

```bash
uptime && nproc                 # Load average vs CPU cores
free -h                         # Memory pressure
sudo dmesg -T | grep -i oom | tail   # Kernel OOM kills
df -h && df -i                  # Disk space AND inodes
sudo ss -tulnp                  # Listening ports and owning PIDs
```

### ☸️ Kubernetes Incident Triage

```bash
kubectl get events -A --sort-by=.lastTimestamp | tail -n 15
kubectl describe pod <pod> -n <ns>        # Scheduling, probes, exit codes
kubectl logs <pod> -n <ns> --previous     # Logs of the crashed container
kubectl get endpoints <svc> -n <ns>       # Service selector and readiness
```

| Symptom | What to check first |
| :--- | :--- |
| `Pending` | Resource requests, node selectors, taints, PVC binding |
| `ImagePullBackOff` | Image name, tag, registry credentials |
| `CrashLoopBackOff` | `logs --previous`, command, config, liveness probe |
| `OOMKilled` | Memory limit and actual usage |
| `CreateContainerConfigError` | Missing ConfigMap or Secret |
| Running but not Ready | Readiness probe and dependencies |

> Exit code `137` means the process got SIGKILL. It is often OOM, so confirm with the `OOMKilled` reason.

### 🏗️ Terraform & DevSecOps

```bash
terraform plan -detailed-exitcode   # 0 = no changes, 1 = error, 2 = changes/drift
gitleaks git .                      # Secret scan (older versions: gitleaks detect --source=.)
trivy image --severity HIGH,CRITICAL --exit-code 1 <img>   # CVE gate
```

> For offline use, Trivy needs a previously downloaded database. Add `--skip-db-update`.

---

## 🎤 3. Interview-Day Playbook

| Phase | Rules |
| :--- | :--- |
| **Before** | Review the cheat sheet and 3 flagship project diagrams. Stop cramming 30 minutes early. Test mic and camera, keep water ready. |
| **During** | Clarify requirements first. Answer in numbered steps. State trade-offs (cost, security, complexity). |
| **When stuck** | Do not bluff. Say: *"I would verify the exact syntax in the docs, but here is how I would isolate the root cause..."* |
| **After** | Within 15 minutes, log tough questions and close the gaps before the next interview. |

---

## 🚀 4. 30-Day Career Launch Plan

### Weekly Targets

| Activity | Target |
| :--- | :--- |
| Targeted DevOps / Cloud / SRE applications | 15–20 |
| Referral messages on LinkedIn | 5 |
| Timed mock interviews | 1 |
| Break-and-fix drills (Kubernetes, Terraform, Linux) | 2 × 30 minutes |

Tailor the top 3 resume bullets to each job description.

### Portfolio Polish

- Keep the top 3–4 GitHub repositories pinned
- Give each a clean README and architecture diagram
- Check that no secrets or state files are committed

---

## ❓ 5. Capstone Questions

Answer each one out loud with a timer.

| # | Question | Answer structure |
| :-- | :--- | :--- |
| 1 | Tell me about yourself (60s) | Present → skills → strongest project → target role |
| 2 | Walk through your flagship project (3 min) | Business goal → architecture → security → monitoring → failure modes |
| 3 | Latency spikes 10x after a Friday deploy. First 5 minutes? | Acknowledge → check impact → correlate with deploy → roll back if linked → communicate → investigate |
| 4 | How do Terraform, GitHub Actions, Argo CD, Prometheus and Vault fit together? | Provision → build and test → deploy from Git → observe → manage secrets and identity |
| 5 | Your top 3 questions for the hiring manager? | See below |

**Sample questions to ask:**

1. What does success look like in the first 90 days?
2. How are on-call and incident reviews handled?
3. What is the biggest platform or reliability challenge right now?

---

## ✅ 6. Completion Checklist

- [x] Save `war-room-cheatsheet.md` and `launch-plan.md`
- [ ] Align resume (1–2 pages, metric-driven), LinkedIn and pinned repos
- [ ] Answer all 5 capstone questions out loud with a timer
- [ ] Archive all 90-day notes and diagrams in one folder
- [x] Acknowledge 90 consecutive days of hands-on DevOps practice

---

## 📸 7. Screenshots

### War-Room Cheat Sheet
![War-room cheat sheet](screenshots/01-war-room-cheatsheet.png)

### Launch Plan
![Launch plan](screenshots/02-launch-plan.png)

### Cleanup Safety Check
![Cleanup safety check](screenshots/03-cleanup-safety-check.png)

---

## 🧹 8. Cleanup, Cost & Safety

Verified that no local containers, temporary Kind/Minikube clusters or stray cloud resources remain running.

```bash
docker ps              # Running containers (should be empty)
kind get clusters      # Leftover Kind clusters
minikube status        # Minikube state
```

- **Cloud charges:** $0.00
- **System safety:** Background containers and clusters stopped to free CPU and memory

---

> **90 days built. Systems practised. Go earn the offer.** 💪
