# Day 87 — System Design Sprint: 3 Complete DevOps Architectures

**Assignment:** Timed Whiteboard Drills, Trade-Off Defense & Failure Modeling  
**Environment:** 100% Offline & Zero Cloud Cost (No Docker, Kubernetes, or AWS resources provisioned)

---

## Objective

Execute three complete 40-minute DevOps System Design whiteboards covering high-availability web platforms, enterprise CI/CD + GitOps delivery, and multi-region disaster recovery. Practise narrating every layer—requirements, architecture, security, observability, failure modes, and cost—out loud.

---

## 1. Sprint Plan & The 10-Step Whiteboard Checklist

Folder structure: `day87-system-design-sprint/`
* `design1-ha-web.md`
* `design2-gitops-platform.md`
* `design3-multi-region-dr.md`
* `notes.md`
* `screenshots/`
* `README.md`

**Time Allocation per Design (40 minutes total):**
* **5 minutes:** Clarifying requirements
* **20 minutes:** Drawing and explaining the architecture
* **15 minutes:** Defending failure modes, security, and cost

**Mandatory 10-Step Order:**
1. Requirements & SLOs
2. High-Level Flow
3. Tool Choices
4. Scaling
5. Availability
6. Security
7. Observability
8. Failure Modes
9. Disaster Recovery
10. Cost Optimization

---

## 2. Whiteboard Design 1 — Highly Available Global Web Platform (`design1-ha-web.md`)

**Prompt:** *"Design a production AWS platform for a SaaS application serving 10,000 requests/second with a 99.95% availability SLO, strict network isolation, and zero-downtime releases."*

### 1. Requirements & SLOs
* **Traffic:** 10,000 req/s steady state (bursts up to 25,000 req/s).
* **Availability SLO:** 99.95% (~21.9 minutes max downtime per month).
* **Latency:** p95 < 200ms globally; p99 < 500ms.
* **Security:** Strict network isolation (private subnets for compute and data), TLS 1.3 everywhere, zero static credentials.
* **Releases:** Zero-downtime deployments with automated rollback.

### 2. High-Level Architecture Flow
```text
                         [ Users (Global) ]
                                 |
                         [ Route 53 (DNS) ]
                                 |
                  [ CloudFront CDN + AWS WAF ]
                     /                     \
        (Static Assets)                 (Dynamic API)
               /                             \
    [ S3 Bucket ]                 [ Multi-AZ Public ALB ]
  (via VPC Endpoint)                    (TLS 1.3)
                                             |
         +-----------------------------------+-----------------------------------+
         | (AZ-a)                            | (AZ-b)                            | (AZ-c)
  [ Private Subnet ]                  [ Private Subnet ]                  [ Private Subnet ]
  EKS / ASG Compute                   EKS / ASG Compute                   EKS / ASG Compute
  (HPA + Karpenter + PDB)             (HPA + Karpenter + PDB)             (HPA + Karpenter + PDB)
         |                                   |                                   |
         +-------------------+---------------+-------------------+---------------+
                             |                                   |
               [ ElastiCache Redis ]                 [ Multi-AZ RDS PostgreSQL ]
                  (Cluster Mode)                       (Primary + Read Replicas)
                                                                 |
                                                    [ Secrets Manager / Vault ]
```

### 3. Tool Choices
* **Edge & Security:** Route 53, CloudFront CDN, AWS WAF.
* **Ingress:** Multi-AZ Application Load Balancer (ALB) with ACM TLS 1.3 certificates.
* **Compute:** Amazon EKS across 3 AZs using HPA (Horizontal Pod Autoscaler), Karpenter (node autoscaling), and PodDisruptionBudgets (PDB).
* **Data & Caching:** ElastiCache Redis (Cluster Mode) + Multi-AZ RDS PostgreSQL with Read Replicas and RDS Proxy/PgBouncer for connection pooling.
* **Storage & Secrets:** S3 (via Gateway VPC Endpoint) and AWS Secrets Manager / HashiCorp Vault.

### 4. Scaling
* **Edge Offload:** CloudFront caches static assets and cacheable API responses; Redis absorbs 80%+ of hot reads before they hit RDS.
* **Compute:** HPA scales pods based on CPU/RPS; Karpenter provisions right-sized EC2 nodes in seconds.
* **Database:** Read traffic routes to RDS Read Replicas; write traffic goes to Primary with connection pooling (RDS Proxy).

### 5. Availability
* **Multi-AZ Spread:** Compute, ALB, and NAT Gateways spread across 3 AZs.
* **PodDisruptionBudget (PDB):** Guarantees minimum available pods during node drains and rolling updates.
* **Zero-Downtime Releases:** Rolling updates with Kubernetes readiness probes and ALB health checks.

### 6. Security
* **Network Isolation:** Only ALB sits in public subnets; EKS nodes, Redis, and RDS sit in private subnets.
* **Edge Protection:** AWS WAF blocks OWASP Top 10, SQLi, and DDoS spikes.
* **Encryption & Access:** TLS 1.3 in transit, KMS encryption at rest (RDS, S3, EBS, Secrets Manager), IAM Roles for Service Accounts (IRSA).

### 7. Observability
* **Metrics:** Prometheus + Grafana (RED metrics: Rate, Errors, Duration) and CloudWatch for ALB/RDS/NAT.
* **Logs:** Fluent Bit shipping structured JSON logs to Loki/CloudWatch with 14–30 day retention tiers.
* **Tracing & Alerting:** OpenTelemetry + Jaeger/X-Ray; Alertmanager routing SLO burn-rate alerts to PagerDuty/Slack.

### 8. Failure Modes
* **Single AZ Outage:** ALB stops routing to unhealthy AZ; RDS promotes standby automatically in ~60–120s; per-AZ NAT prevents cross-AZ egress failure.
* **Database Bottleneck:** Hot reads absorbed by Redis and Read Replicas; RDS Proxy prevents connection exhaustion during pod spikes.
* **Bad Deployment:** Readiness probes fail before traffic shifts; rollback triggered automatically.

### 9. Disaster Recovery
* **Backups:** Automated daily RDS snapshots (7–35 day retention) + point-in-time recovery (PITR).
* **S3 & IaC:** S3 versioning enabled; entire VPC, EKS, and RDS managed in Terraform for rapid rebuilds.

### 10. Cost Optimization
* **VPC Endpoints:** Gateway Endpoint for S3 and Interface Endpoints for ECR/Secrets Manager to cut NAT Gateway data-processing bills.
* **Compute & Logs:** Karpenter consolidation + Spot Instances for stateless pods + Compute Savings Plans; right-size pod CPU/memory requests & limits; 14–30 day log retention tiers.

### Key Points to Defend & Trade-Offs (Design 1)
1. **Amazon EKS vs. Amazon ECS (Fargate):** Choose EKS for multi-team scale, GitOps, Karpenter, and portability; ECS is better for small teams wanting low ops overhead.
2. **Per-AZ NAT Gateway vs. Single NAT Gateway:** Single NAT is cheaper but creates a single point of failure across AZs and incurs cross-AZ data transfer fees. Per-AZ NAT preserves true Multi-AZ isolation.
3. **Horizontal Read Scaling (Redis + Read Replicas) vs. Vertical RDS Scaling:** Vertical scaling hits hardware limits and requires downtime to resize. Offloading reads horizontally absorbs 80%+ of traffic cleanly.

---

## 3. Whiteboard Design 2 — Enterprise CI/CD & GitOps Platform (50+ Services) (`design2-gitops-platform.md`)

**Prompt:** *"Design a standardized, secure delivery platform for 50 microservices deployed to Amazon EKS across dev, staging, and prod with automated rollbacks and supply-chain verification."*

### 1. Requirements & SLOs
* **Scale:** 50+ microservices across `dev`, `staging`, and `prod` environments.
* **Security:** Zero static AWS credentials, immutable image tags, supply-chain signing/verification, and strict namespace isolation.
* **Reliability:** Automated canary rollbacks on SLO breaches with zero-downtime deployments.

### 2. High-Level Architecture Flow
```text
Developer PR
     |
GitHub Actions (Unit Tests + Gitleaks + SonarQube)
     |
Docker Build (Git SHA Tag) -> Trivy Scan + SBOM + Cosign Sign -> Push ECR (OIDC)
     |
PR to GitOps Repo -> ArgoCD Reconciles EKS (Kustomize / Helm Overlays)
     |
Kyverno Verifies Image Signature
     |
Argo Rollouts (Canary + Prometheus SLO Gate)
```

### 3. Tool Choices
* **CI:** GitHub Actions with OIDC federation to AWS.
* **Security & Supply Chain:** Gitleaks, SonarQube, Trivy, SBOM generation, Cosign signing, Kyverno admission controller.
* **Registry:** Amazon ECR (immutable tags with Git SHA).
* **GitOps & CD:** ArgoCD with Kustomize/Helm overlays + Argo Rollouts.
* **Observability Gate:** Prometheus SLO metrics for automated canary analysis.

### 4. Scaling
* **Standardization:** Reusable GitHub Actions workflows and shared Helm/Kustomize templates avoid duplicating pipeline config across 50+ services.
* **Runners:** Auto-scaled self-hosted or ephemeral CI runners handle concurrent builds.
* **Cluster:** Karpenter scales EKS worker nodes dynamically across namespaces.

### 5. Availability
* **GitOps Pull Model:** ArgoCD reconciles desired state continuously and self-heals manual drift.
* **Progressive Delivery:** Argo Rollouts shifts traffic gradually (e.g., 10% -> 50% -> 100%) and aborts automatically if Prometheus 5xx error rate breaches threshold.

### 6. Security
* **Zero Static Keys:** GitHub Actions uses OIDC federation to assume short-lived IAM roles for ECR pushes.
* **Immutable Tags:** Only Git SHA tags are deployed (never `:latest`).
* **Admission Control:** Kyverno blocks unsigned or unverified images from running in EKS.
* **Multi-Tenancy:** Namespace-per-team isolation with RBAC, `ResourceQuota`, and default-deny `NetworkPolicies`.

### 7. Observability
* **Metrics:** Prometheus tracks deployment success, latency, and 5xx error rates per microservice.
* **Auditability:** Every production change is tracked as a signed Git commit and PR in the GitOps repo.
* **Alerts:** Failed syncs, Kyverno rejections, and canary aborts alert Slack/PagerDuty.

### 8. Failure Modes
* **Bad Release:** Prometheus detects rising 5xx errors -> Argo Rollouts automatically aborts and rolls back to the previous stable revision.
* **Compromised Image:** Missing or invalid Cosign signature -> Kyverno rejects the pod before scheduling.
* **Noisy Neighbor Service:** `ResourceQuota` and `LimitRange` prevent one team's traffic spike from starving other services.

### 9. Disaster Recovery
* **Stateless Rebuild:** Because everything lives in Git (application manifests + Terraform), ArgoCD can bootstrap a fresh EKS cluster from GitOps repos quickly.
* **Registry Protection:** ECR replication and immutable image retention allow instant rollbacks to older SHAs.

### 10. Cost Optimization
* **Ephemeral Runners:** Spin up CI runners only during builds instead of paying for idle servers.
* **ECR Lifecycle Policies:** Automatically expire old untagged or unused non-prod images.
* **Right-Sizing:** `ResourceQuotas` prevent teams from over-provisioning CPU/memory requests.

### Key Points to Defend & Trade-Offs (Design 2)
1. **GitOps (ArgoCD) vs. Push-Based CI/CD:** GitOps provides stronger security (cluster credentials never leave EKS), drift detection, and easy Git-based rollbacks.
2. **Git SHA Tags vs. `:latest`:** `:latest` breaks reproducibility and rollback safety; immutable SHA tags guarantee exact auditability.
3. **Argo Rollouts (Canary) vs. Standard RollingUpdate:** Canary with Prometheus SLO gates catches production issues at 5–10% traffic before impacting all users.

---

## 4. Whiteboard Design 3 — Multi-Region DR & Observability Architecture (`design3-multi-region-dr.md`)

**Prompt:** *"Design a multi-region Disaster Recovery and centralized observability architecture with Target RTO < 15 minutes and Target RPO < 5 minutes for a mission-critical fintech API."*

### 1. Requirements & SLOs
* **Target RTO (Recovery Time Objective):** < 15 minutes.
* **Target RPO (Recovery Point Objective):** < 5 minutes.
* **Workload:** Mission-critical fintech API requiring strict data durability and centralized observability.
* **DR Strategy:** Warm Standby (balances fast failover with cost control).

### 2. High-Level Architecture Flow
```text
Primary Region (us-east-1)                  DR Region (us-west-2 Warm Standby)
--------------------------                  ----------------------------------
Route 53 Health Check (Active)  ----------> Route 53 Failover Record (Standby)
EKS Active (Multi-AZ)                       Pre-provisioned EKS (Scale Out on Failover)
RDS Primary (Multi-AZ)          --Async-->  Cross-Region Read Replica (Lag < 1m)
S3 Primary (CRR)                ---CRR--->  S3 DR Bucket (Object Lock Immutable)
Velero Backups + Terraform + ArgoCD

                      Central Observability Plane
                      ---------------------------
           OTel Collector -> Central Prometheus / Loki / Jaeger
                          -> Multi-Window Burn-Rate Alerts
```

### 3. Tool Choices
* **DNS Failover:** Amazon Route 53 with active health checks and failover routing policy.
* **Compute:** Amazon EKS in both regions; DR cluster runs minimal warm capacity and scales out via ArgoCD + HPA.
* **Database:** Multi-AZ RDS Primary in `us-east-1` with Cross-Region Read Replica in `us-west-2`.
* **Storage & Backups:** S3 Cross-Region Replication (CRR) with Object Lock (immutable) + Velero for Kubernetes backups.
* **IaC & GitOps:** Terraform + ArgoCD for reproducible failover configuration.
* **Observability:** OpenTelemetry (OTel) Collector feeding Central Prometheus, Loki, and Jaeger with multi-window burn-rate alerts.

### 4. Scaling
* **Normal Operations:** `us-east-1` handles 100% of live traffic; `us-west-2` runs minimal core services and keeps DB replica warm.
* **On Failover:** Route 53 shifts DNS traffic to `us-west-2`; Karpenter/HPA scales out pre-provisioned EKS nodes to handle full production load.

### 5. Availability
* **Active Health Checks:** Route 53 continuously probes `us-east-1` API endpoints.
* **Fast DB Recovery:** Cross-region async replica keeps lag < 1 minute, well within the < 5 minute RPO target.
* **Immutable Backups:** S3 Object Lock protects backups against accidental deletion or ransomware.

### 6. Security
* **Encryption:** KMS encryption in both regions (region-specific keys).
* **Immutability:** S3 Object Lock ensures DR backup data cannot be tampered with.
* **Access:** Least-privilege IAM roles and cross-region replication policies scoped strictly to required buckets/DBs.

### 7. Observability
* **Unified Telemetry:** OTel Collectors in both regions ship metrics, logs, and traces to a central Prometheus, Loki, and Jaeger stack.
* **Alerting:** Multi-window burn-rate alerts detect fast error-budget consumption early and page on-call engineers.
* **Replication Lag Monitoring:** Dedicated alerts on RDS cross-region replication lag and S3 CRR failures.

### 8. Failure Modes
* **Primary Region Outage:** Route 53 health check fails -> DNS flips to `us-west-2` -> Promote RDS cross-region read replica to Primary -> Scale out EKS compute via ArgoCD + HPA.
* **Observability Pipeline Outage:** Local buffering in OTel Collector prevents telemetry loss during brief network partitions.
* **Drift in DR Region:** ArgoCD continuously reconciles both clusters from Git so DR stays identical to Primary.

### 9. Disaster Recovery Validation
* **Quarterly Game Days:** Run timed DR failover drills every quarter to verify `RTO < 15 minutes` and `RPO < 5 minutes` in reality.
* **Automated Runbooks:** Document exact promotion, DNS flip, and rollback steps so engineers don't rely on memory during incidents.

### 10. Cost Optimization
* **Warm Standby vs. Active-Active:** Avoids paying 2x full Active-Active compute costs while still meeting the `RTO < 15m` requirement.
* **Minimal Baseline in DR:** Scale DR worker nodes down during normal operations and burst only during failover or drills.
* **Log Retention Tiers:** Keep hot metrics/logs for 14–30 days and archive older audit data to S3 Glacier.

### Key Points to Defend & Trade-Offs (Design 3)
1. **Warm Standby vs. Pilot Light:** Pilot Light is cheaper but takes longer to boot/scale up; Warm Standby keeps critical components running to reliably hit `RTO < 15 minutes`.
2. **Warm Standby vs. Active-Active:** Active-Active offers near-zero RTO but doubles infrastructure cost and adds complex multi-region write conflicts.
3. **Centralized Observability vs. Per-Cluster Prometheus:** Centralized stacks simplify cross-region correlation, while per-cluster Prometheus with remote-write (Thanos/Mimir) reduces blast radius during a regional outage.

---

## 5. Architecture Trade-Offs & Failure-Mode Reference

| Decision / Failure | Option A vs. Option B | How to Defend in an Interview |
| :--- | :--- | :--- |
| **Compute Platform** | Amazon ECS (Fargate) vs. Amazon EKS | Choose ECS for small teams wanting low ops overhead; choose EKS for multi-team scale, GitOps, and portable ecosystem. |
| **DR Strategy** | Pilot Light vs. Warm Standby vs. Active-Active | Match strategy strictly to business RTO/RPO and budget—never default to Active-Active unless near-zero RTO is required. |
| **Single AZ Outage** | Multi-AZ ASG/EKS + Multi-AZ RDS + per-AZ NAT | ALB routes around unhealthy AZ automatically; RDS promotes standby in ~60–120s; verify no single NAT Gateway bottleneck. |
| **Database Bottleneck** | Vertical scaling vs. Redis Cache + Read Replicas | Offload hot reads to ElastiCache Redis and RDS Read Replicas first; use connection pooling (PgBouncer / RDS Proxy). |
| **Cost Spike** | NAT Egress + Over-provisioned Nodes + Log Retention | Add S3/ECR VPC Endpoints, right-size Pod requests/limits, use Spot/Savings Plans, and set 14–30 day log retention tiers. |

---

## 6. High-Yield System Design Interview Questions & Answers (`notes.md`)

1. **When given an open-ended system design prompt, what are the first five clarifying questions you ask before drawing a single box?**
   * What is the expected traffic (RPS, read/write ratio) and peak burst?
   * What are the Availability SLO, latency targets (p95/p99), and RTO/RPO?
   * What are the security/compliance requirements (encryption, PII, network isolation)?
   * What is the team size, existing stack, and operational maturity?
   * What is the monthly budget constraint?

2. **How do you design a Kubernetes platform so a traffic spike on one microservice cannot starve other services in the same cluster?**
   * Use separate namespaces per team/service with **ResourceQuotas** and **LimitRanges**.
   * Set explicit CPU/memory `requests` and `limits` on every container.
   * Configure **PriorityClasses**, **HPA**, and **PodDisruptionBudgets (PDB)** so critical services stay scheduled and isolated.

3. **Walk through what happens to live user requests when an entire AWS Availability Zone goes offline in your Design 1 architecture.**
   * Route 53 and the Multi-AZ ALB detect failing health checks and stop routing traffic to the dead AZ.
   * Traffic shifts automatically to healthy EKS nodes/pods in the remaining 2 AZs (protected by PDBs and HPA).
   * Multi-AZ RDS promotes the standby instance in ~60–120 seconds, and per-AZ NAT Gateways ensure remaining AZs keep full egress connectivity.

4. **Why is RDS Proxy or PgBouncer often required when running hundreds of Kubernetes Pods against PostgreSQL?**
   * PostgreSQL creates a new process per connection, which quickly exhausts memory/CPU when hundreds of pods open direct connections during scaling.
   * RDS Proxy / PgBouncer pools and multiplexes thousands of short-lived pod connections into a small, safe number of persistent database connections.

5. **How do you keep Terraform state, CI/CD runners, and ArgoCD resilient if the primary region suffers an outage?**
   * Store Terraform state in S3 with versioning and **Cross-Region Replication (CRR)** plus DynamoDB locking (replicated/rebuilt in DR).
   * Keep Git repositories and container images replicated across regions, and run stateless/ephemeral CI runners and a warm ArgoCD instance in the DR region pointing to the same GitOps repo.

6. **Compare centralized observability (one monitoring cluster) vs. per-cluster Prometheus with remote-write (Thanos/Mimir).**
   * **Centralized:** Simpler to manage and gives a single pane of glass for cross-region correlation, but can become a bottleneck or single point of failure.
   * **Per-cluster + remote-write (Thanos/Mimir):** Better fault isolation and local alerting even if the central link drops, plus long-term object-storage retention, at the cost of higher operational complexity.

7. **How do you design zero-downtime database schema migrations across a 50-microservice platform?**
   * Use the **Expand-and-Contract** pattern:
     1. Add new columns/tables in a backward-compatible way (*expand*).
     2. Deploy updated services that write to both old and new fields and read from the new one.
     3. Backfill historical data asynchronously.
     4. Remove old columns/fields once all services have moved (*contract*).

8. **What is your strategy for preventing runaway cloud costs on a rapidly growing EKS + observability stack?**
   * Use VPC Endpoints (S3/ECR/Secrets Manager) to cut NAT Gateway egress charges.
   * Right-size pod CPU/memory requests, use Karpenter + Spot/Savings Plans for compute.
   * Drop noisy/unused metrics and enforce 14–30 day hot log retention tiers with archival to S3 Glacier.

9. **How would you scale Design 1 down for a 5-person startup with a $500/month AWS budget?**
   * Replace EKS with **ECS Fargate** (or a single-AZ/small Auto Scaling Group) to eliminate EKS control-plane and ops overhead.
   * Use a single smaller RDS instance with automated backups instead of Multi-AZ + Read Replicas.
   * Use a single NAT Gateway (or public subnets with strict Security Groups), basic CloudWatch alarms instead of a full Prometheus/Grafana/Loki cluster, and keep S3 + CloudFront for static assets.

10. **How do you prove to leadership that your `RTO < 15 minutes` and `RPO < 5 minutes` targets actually work in reality?**
    * Run **quarterly timed DR Game Days** where you simulate a primary region failure in staging/prod.
    * Measure exact time to flip Route 53, promote the RDS read replica, and scale out DR EKS nodes.
    * Share the timestamped metrics, runbook updates, and any gaps found with leadership.

---

## 7. Submission Checklist

- [x] `design1-ha-web.md` created following the 10-step framework with ASCII diagram and 3 explicit trade-offs.
- [x] `design2-gitops-platform.md` created following the 10-step framework with ASCII diagram and 3 explicit trade-offs.
- [x] `design3-multi-region-dr.md` created following the 10-step framework with ASCII diagram and 3 explicit trade-offs.
- [x] `notes.md` created covering all 10 high-yield spoken interview questions.
- [x] `README.md` created with complete Day 87 documentation (nothing skipped).
- [ ] Rehearse or record a 5-minute spoken walkthrough of one complete design without reading from notes.

---

## 8. Cleanup, Cost & Safety Note

This sprint day is **100% offline and whiteboard-focused**—zero AWS resources or cloud charges are incurred. Focus on drawing clean, modular diagrams and stating trade-offs calmly before the interviewer asks.

> *Clarify requirements. Design for failure. Justify every trade-off.*
