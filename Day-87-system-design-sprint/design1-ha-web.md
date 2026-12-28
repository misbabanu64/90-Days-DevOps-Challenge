# Whiteboard Design 1: Highly Available Global Web Platform

**Prompt:** Design a production AWS platform for a SaaS application serving 10,000 requests/second with a 99.95% availability SLO, strict network isolation, and zero-downtime releases.

## 1. Requirements & SLOs
- **Traffic:** 10,000 req/s steady state (bursts up to 25,000 req/s).
- **Availability SLO:** 99.95% (~21.9 minutes max downtime per month).
- **Latency:** p95 < 200ms globally; p99 < 500ms.
- **Security:** Strict network isolation (private subnets for compute and data), TLS 1.3 everywhere, zero static credentials.
- **Releases:** Zero-downtime deployments with automated rollback.

## 2. High-Level Architecture Flow
Users (Global)
  |
Route 53 (DNS)
  |
CloudFront CDN + AWS WAF
  |-- Static Assets --> S3 Bucket (via Gateway VPC Endpoint)
  |-- Dynamic API   --> Multi-AZ Public ALB (TLS 1.3)
                          |
       +------------------+------------------+
       | (AZ-a)           | (AZ-b)           | (AZ-c)
  Private Subnet     Private Subnet     Private Subnet
  EKS / ASG Compute  EKS / ASG Compute  EKS / ASG Compute
  (HPA+Karpenter+PDB)(HPA+Karpenter+PDB)(HPA+Karpenter+PDB)
       |                  |                  |
       +------------------+------------------+
                |                   |
      ElastiCache Redis     Multi-AZ RDS PostgreSQL
       (Cluster Mode)       (Primary + Read Replicas)
                                    |
                          Secrets Manager / Vault

## 3. Tool Choices
- **Edge & Security:** Route 53, CloudFront CDN, AWS WAF.
- **Ingress:** Multi-AZ Application Load Balancer (ALB) with ACM TLS 1.3 certificates.
- **Compute:** Amazon EKS across 3 AZs using HPA, Karpenter, and PodDisruptionBudgets (PDB).
- **Data & Caching:** ElastiCache Redis (Cluster Mode) + Multi-AZ RDS PostgreSQL with Read Replicas and RDS Proxy/PgBouncer.
- **Storage & Secrets:** S3 (via Gateway VPC Endpoint) and AWS Secrets Manager / Vault.

## 4. Scaling
- **Edge Offload:** CloudFront caches static assets; Redis absorbs 80%+ of hot reads before they hit RDS.
- **Compute:** HPA scales pods based on CPU/RPS; Karpenter provisions right-sized nodes.
- **Database:** Reads route to RDS Read Replicas; writes go to Primary with connection pooling (RDS Proxy).

## 5. Availability
- **Multi-AZ Spread:** Compute, ALB, and NAT Gateways spread across 3 AZs.
- **PodDisruptionBudget (PDB):** Protects availability during node drains and rolling updates.
- **Zero-Downtime Releases:** Rolling updates with readiness probes and ALB health checks.

## 6. Security
- **Network Isolation:** Only ALB sits in public subnets; EKS nodes, Redis, and RDS sit in private subnets.
- **Edge Protection:** AWS WAF blocks OWASP Top 10, SQLi, and DDoS spikes.
- **Encryption & Access:** TLS 1.3 in transit, KMS at rest, IAM Roles for Service Accounts (IRSA).

## 7. Observability
- **Metrics:** Prometheus + Grafana (RED metrics) and CloudWatch.
- **Logs:** Fluent Bit shipping structured JSON logs with 14-30 day retention tiers.
- **Tracing & Alerts:** OpenTelemetry + Jaeger; Alertmanager routing SLO burn-rate alerts.

## 8. Failure Modes
- **Single AZ Outage:** ALB routes around unhealthy AZ; RDS promotes standby in ~60-120s; per-AZ NAT prevents cross-AZ bottleneck.
- **Database Bottleneck:** Hot reads absorbed by Redis and Read Replicas; RDS Proxy prevents connection exhaustion.

## 9. Disaster Recovery
- **Backups:** Automated daily RDS snapshots + point-in-time recovery (PITR).
- **S3 & IaC:** S3 versioning enabled; entire infrastructure managed in Terraform.

## 10. Cost Optimization
- **VPC Endpoints:** Gateway Endpoint for S3 and Interface Endpoints for ECR/Secrets Manager to cut NAT bills.
- **Compute & Logs:** Right-size pod requests/limits, use Spot/Savings Plans, and set 14-30 day log retention.

## Key Trade-Offs
1. **Amazon EKS vs. ECS (Fargate):** Choose EKS for multi-team scale, GitOps, and portable ecosystem; ECS is better for small teams wanting low ops overhead.
2. **Per-AZ NAT vs. Single NAT:** Single NAT is cheaper but creates a single point of failure across AZs; per-AZ NAT preserves true Multi-AZ isolation.
3. **Redis + Read Replicas vs. Vertical RDS Scaling:** Horizontal read offloading absorbs 80%+ of traffic cleanly without resizing downtime.
