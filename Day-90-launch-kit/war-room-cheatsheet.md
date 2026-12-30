# Day 90: DevOps War-Room Command Cheat Sheet
> **5-Minute Pre-Interview Quick Reference** | Author: Misba Banu (`misbabanu64`)

---

## 1. Linux 60-Second Triage
```bash
uptime && nproc                          # Load average vs CPU cores
free -h && dmesg -T | grep -i oom | tail # Memory pressure & OOM kills
df -h && df -i                           # Disk space AND inode exhaustion
ss -tulnp                                # Listening ports & owning PIDs
```

## 2. Kubernetes Incident Triage
```bash
kubectl get events -A --sort-by=.lastTimestamp | tail -n 15  # Cluster-wide recent events
kubectl describe pod <pod> -n <ns>                           # Scheduling, probes, exit codes (137=OOM)
kubectl logs <pod> -n <ns> --previous                        # CrashLoopBackOff root cause
kubectl get endpoints <svc> -n <ns>                          # Verify Service selector & readiness
```

## 3. Terraform & DevSecOps Checks
```bash
terraform plan -detailed-exitcode          # 0=clean, 1=error, 2=drift/changes
gitleaks detect --source=.                 # Shift-left secret scan
trivy image --severity HIGH,CRITICAL <img> # Container CVE gate
```

## 4. Interview-Day 4-Phase Playbook
- **Before the Call:** Review this 1-page cheat sheet + 3 flagship diagrams; stop cramming 30 mins early; test mic, camera, and water.
- **During the Call:** Clarify requirements first; answer in numbered steps; state trade-offs (cost, security, complexity) proactively.
- **When Stuck:** Never freeze or bluff — *"I would verify that exact syntax in the docs, but here is how I isolate the root cause conceptually..."*
- **After the Call:** Log every tough question within 15 minutes and close any gap before the next round.

## 5. Quick Failure-Mode Recall (6 Pillars)
| Pillar | Top Failure Mode to Watch |
| :--- | :--- |
| **Linux, Git & Containers** | Inode exhaustion (`df -i`), OOM kills, running containers as `root` |
| **Cloud & IaC** | State drift, missing remote state lock, accidental destroy during refactor |
| **Kubernetes & GitOps** | `CrashLoopBackOff` / exit code `137`, broken Service selector, bad liveness probe |
| **Observability & SRE** | Alert fatigue, missing `trace_id` correlation between logs/metrics/traces |
| **DevSecOps & DR** | Leaked secrets in Git history, untested backups (unverified RTO/RPO) |
| **System Design & STAR** | Skipping trade-offs (cost vs reliability vs complexity) |
