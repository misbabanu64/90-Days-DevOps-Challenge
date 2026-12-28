# Whiteboard Design 3: Multi-Region DR & Observability Architecture

**Prompt:** Design a multi-region Disaster Recovery and centralized observability architecture with Target RTO < 15 minutes and Target RPO < 5 minutes for a mission-critical fintech API.

## 1. Requirements & SLOs
- **Target RTO (Recovery Time Objective):** < 15 minutes.
- **Target RPO (Recovery Point Objective):** < 5 minutes.
- **Workload:** Mission-critical fintech API requiring strict data durability and centralized observability.
- **DR Strategy:** Warm Standby (balances fast failover with cost control).

## 2. High-Level Architecture Flow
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

## 3. Tool Choices
- **DNS Failover:** Amazon Route 53 with active health checks and failover routing policy.
- **Compute:** Amazon EKS in both regions; DR cluster runs minimal warm capacity and scales out via ArgoCD + HPA.
- **Database:** Multi-AZ RDS Primary in `us-east-1` with Cross-Region Read Replica in `us-west-2`.
- **Storage & Backups:** S3 Cross-Region Replication (CRR) with Object Lock (immutable) + Velero for Kubernetes backups.
- **IaC & GitOps:** Terraform + ArgoCD for reproducible failover configuration.
- **Observability:** OpenTelemetry (OTel) Collector feeding Central Prometheus, Loki, and Jaeger with multi-window burn-rate alerts.

## 4. Scaling
- **Normal Operations:** `us-east-1` handles 100% of live traffic; `us-west-2` runs minimal core services and keeps DB replica warm.
- **On Failover:** Route 53 shifts DNS traffic to `us-west-2`; Karpenter/HPA scales out pre-provisioned EKS nodes to handle full production load.

## 5. Availability
- **Active Health Checks:** Route 53 continuously probes `us-east-1` API endpoints.
- **Fast DB Recovery:** Cross-region async replica keeps lag < 1 minute, well within the < 5 minute RPO target.
- **Immutable Backups:** S3 Object Lock protects backups against accidental deletion or ransomware.

## 6. Security
- **Encryption:** KMS encryption in both regions (region-specific keys).
- **Immutability:** S3 Object Lock ensures DR backup data cannot be tampered with.
- **Access:** Least-privilege IAM roles and cross-region replication policies scoped strictly to required buckets/DBs.

## 7. Observability
- **Unified Telemetry:** OTel Collectors in both regions ship metrics, logs, and traces to a central Prometheus, Loki, and Jaeger stack.
- **Alerting:** Multi-window burn-rate alerts detect fast error-budget consumption early and page on-call engineers.
- **Replication Lag Monitoring:** Dedicated alerts on RDS cross-region replication lag and S3 CRR failures.

## 8. Failure Modes
- **Primary Region Outage:** Route 53 health check fails -> DNS flips to `us-west-2` -> Promote RDS cross-region read replica to Primary -> Scale out EKS compute via ArgoCD + HPA.
- **Observability Pipeline Outage:** Local buffering in OTel Collector prevents telemetry loss during brief network partitions.
- **Drift in DR Region:** ArgoCD continuously reconciles both clusters from Git so DR stays identical to Primary.

## 9. Disaster Recovery Validation
- **Quarterly Game Days:** Run timed DR failover drills every quarter to verify RTO < 15 minutes and RPO < 5 minutes in reality.
- **Automated Runbooks:** Document exact promotion, DNS flip, and rollback steps so engineers don't rely on memory during incidents.

## 10. Cost Optimization
- **Warm Standby vs. Active-Active:** Avoids paying 2x full Active-Active compute costs while still meeting the RTO < 15m requirement.
- **Minimal Baseline in DR:** Scale DR worker nodes down during normal operations and burst only during failover or drills.
- **Log Retention Tiers:** Keep hot metrics/logs for 14–30 days and archive older audit data to S3 Glacier.

## Key Trade-Offs
1. **Warm Standby vs. Pilot Light:** Pilot Light is cheaper but takes longer to boot/scale up; Warm Standby keeps critical components running to reliably hit RTO < 15 minutes.
2. **Warm Standby vs. Active-Active:** Active-Active offers near-zero RTO but doubles infrastructure cost and adds complex multi-region write conflicts.
3. **Centralized Observability vs. Per-Cluster Prometheus:** Centralized stacks simplify cross-region correlation, while per-cluster Prometheus with remote-write (Thanos/Mimir) reduces blast radius during a regional outage.
