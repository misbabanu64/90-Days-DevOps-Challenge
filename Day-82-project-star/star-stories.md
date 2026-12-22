# Day 82: Five Behavioral STAR Stories

---

## 1. Production Incident / High-Pressure Debugging (Port Conflict & Service Triage)
* **Situation:** During a Linux incident triage drill, a local web service became unreachable on port `8089`, causing connection errors.
* **Task:** Identify what was blocking the port, safely restore availability without impacting other running processes, and document the root cause.
* **Action:**
  * Checked system baseline health first (`uptime`, `free -h`, `df -h`) and sorted active processes by CPU/memory (`ps aux --sort=-%cpu`) to rule out resource exhaustion.
  * Used `ss -tulnp | grep 8089` to trace the conflicting process binding to port `8089` and identified the exact `python3` PIDs (`2817` and `2982`).
  * Terminated them gracefully using `kill -TERM` instead of forcing `kill -9`, then re-verified with `ss -tulnp | grep 8089` and `ps aux | grep http.server`.
* **Result:** Port `8089` cleared cleanly with no unintended side effects, and I documented a reusable postmortem checklist so future port conflicts can be resolved in under 2 minutes.

---

## 2. Technical Disagreement / Trade-Off (Security Gate vs. Speed)
* **Situation:** While designing the CI/CD pipeline for containerized workloads, there was a trade-off between pushing images quickly to keep builds fast versus adding Trivy vulnerability scanning and Kyverno policy checks as blocking gates.
* **Task:** Decide whether security checks should run as warnings or hard gates without slowing down daily iteration.
* **Action:**
  * Benchmarked the build pipeline duration with and without Trivy scanning and reviewed which vulnerabilities actually posed runtime risk (`HIGH`/`CRITICAL` vs. `LOW`).
  * Proposed a balanced approach: fail the pipeline only on `CRITICAL`/`HIGH` unpatched vulnerabilities, keep `LOW`/`MEDIUM` as informational warnings, and use lightweight base images to reduce both scan time and attack surface.
  * Documented the policy criteria clearly so any developer could understand why a build failed and how to fix it quickly.
* **Result:** Caught high-risk container issues before deployment while keeping pipeline execution fast and predictable for regular commits.

---

## 3. Automation & Efficiency Win (AWS CI/CD & Terraform)
* **Situation:** Deploying updates manually to servers took repeated SSH steps, manual builds, and config edits—making deployments slow and easy to mess up.
* **Task:** Automate the build, packaging, and deployment flow so every code push followed the exact same repeatable process.
* **Action:**
  * Built an automated AWS CodePipeline + CodeBuild workflow integrated with GitHub to containerize the app with Docker and deploy automatically.
  * Used reusable Terraform modules with variables and lifecycle rules to provision and tear down lab infrastructure consistently instead of clicking through the console.
  * Added verification steps post-deploy and clean teardown commands to keep cloud costs at zero after labs.
* **Result:** Reduced manual deployment steps to a single `git push`, eliminated configuration drift between runs, and kept infrastructure setup/cleanup fast and repeatable.

---

## 4. Mistake & Ownership (Configuration / Git & Command Errors)
* **Situation:** During my hands-on practice, I caught a couple of real mistakes—such as typing a placeholder (`kill -TERM <PID>` typo) during triage, and forgetting to stage/commit untracked files (`git add`) before checking GitHub remotely.
* **Task:** Own the mistake immediately, fix the state safely without corrupting files or history, and put a simple guardrail in place so it wouldn't happen again.
* **Action:**
  * Stopped, read the exact terminal error and `git status` output instead of guessing or rerunning destructive commands.
  * Corrected the exact PID/command safely and followed a strict `git status` → `git add` → `git commit` → `git push` verification loop.
  * Added a quick end-of-day checklist covering `git status`, secret/state file checks, and resource cleanup before pushing to `origin/main`.
* **Result:** Kept my public `90-Days-DevOps-Challenge` repository clean and accurate, with zero leaked secrets, no lost work, and much faster troubleshooting when an error pops up.

---

## 5. Learning Fast Under Ambiguity (GitOps & Observability Stack)
* **Situation:** Moving into the later stages of my 90-Days DevOps Challenge, I had to configure and troubleshoot tools I hadn't used in production before—like ArgoCD, Helm, Prometheus, Alertmanager, Loki, and HashiCorp Vault—on a resource-constrained 7-year-old laptop.
* **Task:** Master the core architecture, run working labs safely without overheating my laptop, and explain the trade-offs clearly in documentation.
* **Action:**
  * Broke each topic into small, verifiable steps: check prerequisites, deploy one component at a time using lightweight `kind` clusters or Docker Compose, inspect logs/pods, and verify metrics in the UI.
  * Recorded real outputs, error fixes, and screenshots as evidence, then shut down daemons and removed temporary namespaces immediately after each session.
  * Summarized every day's architecture and troubleshooting lessons in structured `README.md` files and LinkedIn posts to reinforce retention.
* **Result:** Completed 80+ consecutive days of hands-on DevOps labs reliably on limited hardware, building practical confidence across GitOps, observability, security, and cloud operations.
