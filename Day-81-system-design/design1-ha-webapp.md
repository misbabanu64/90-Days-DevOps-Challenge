# Design 1: Highly Available Global E-Commerce Web Application (AWS)

**Prompt:** Design a highly available e-commerce web application on AWS serving 5,000 requests/second with a 99.95% availability SLO, zero-downtime deployments, and strict PCI-style network isolation.

## 1. Requirements & Assumptions
- **Traffic Scale:** ~5,000 RPS peak (70% read/browse, 25% cart/search, 5% checkout/payment).
- **Availability SLO:** 99.95% (~4.38 hours max downtime/year, ~21.9 minutes/month).
- **Latency Target:** p95 < 200ms for browsing/APIs, p95 < 500ms for checkout.
- **Compliance & Security:** Strict PCI-style network isolation (database and payment tiers in private isolated subnets, encryption in transit and at rest).
- **Deployment Goal:** Zero-downtime deployments with fast rollback.

## 2. High-Level Architecture

    Users -> Route 53 -> CloudFront CDN + AWS WAF -> Public ALB (Multi-AZ)
                                                          |
                        +---------------------------------+---------------------------------+
                        | AZ-a                                                              | AZ-b
                        v                                                                   v
              Private App Subnet                                                  Private App Subnet
              EKS Nodes (HPA + PDB)                                               EKS Nodes (HPA + PDB)
                  |           |                                                       |           |
                  v           v                                                       v           v
              NAT GW-a   VPC Endpoints                                            NAT GW-b   VPC Endpoints
                          (S3, ECR, Secrets)                                                  (S3, ECR, Secrets)
                  |                                                                   |
                  +---------------------------------+---------------------------------+
                                                    v
                              Isolated Data Subnets (No Direct Internet Access)
                               - ElastiCache Redis (Cluster Mode, Multi-AZ)
                               - RDS PostgreSQL Primary (AZ-a) -> Standby (AZ-b) + Read Replicas
                               - Amazon S3 (Static Assets via Gateway VPC Endpoint)

## 3. Technology Choices & Trade-Offs
- **Amazon EKS vs. ECS Fargate:** Chosen **EKS** for portability, fine-grained Kubernetes controls (PDB, NetworkPolicy, HPA), and ArgoCD GitOps support. *Trade-off:* Higher operational overhead than ECS Fargate.
- **RDS PostgreSQL vs. DynamoDB:** Chosen **RDS PostgreSQL** for ACID transactions required in checkout and inventory. *Trade-off:* Less elastic write scaling than DynamoDB, mitigated by Redis caching and read replicas.
- **ElastiCache Redis (Cluster Mode):** Caches sessions and product catalogs to handle 5,000 RPS without overloading the database.

## 4. Scalability
- Stateless app pods (cart/session stored in Redis).
- **HPA** scales pods on CPU/RPS; **Karpenter / Cluster Autoscaler** scales EC2 nodes across AZs.
- **RDS Read Replicas** serve read-heavy queries; **CloudFront** caches static assets at the edge.

## 5. Availability (99.95% SLO)
- **Preventing Single AZ Outage from Breaking Checkout:**
  - Checkout pods use topologySpreadConstraints across AZs and a PodDisruptionBudget (maxUnavailable: 1).
  - **RDS Multi-AZ** keeps a synchronous standby in a second AZ for automatic failover (~60-120s).
  - **One NAT Gateway per AZ** so losing AZ-a does not break outbound payment API calls in AZ-b.
  - ALB health checks stop routing traffic to unhealthy AZs.
- **Zero-Downtime Rollouts:** Rolling updates / Argo Rollouts with readinessProbe, livenessProbe, and preStop hooks.

## 6. Security (PCI Isolation & Secrets)
- **Subnets:** Public (ALB, NAT GW only), Private (EKS nodes), Isolated (RDS, Redis with no internet route).
- **Secrets Without Hardcoded Credentials:** Store secrets in **AWS Secrets Manager / HashiCorp Vault**, inject into pods via **External Secrets Operator / CSI Driver**, and authenticate using **IRSA** (no static AWS keys).
- **Network & Access:** TLS everywhere, default-deny NetworkPolicies, strict RBAC, Security Groups, and AWS WAF.

## 7. Monitoring & Observability
- **Golden Signals:** Latency, Traffic, Errors, Saturation.
- **Stack:** Prometheus (metrics), Grafana (dashboards), Loki (logs), OpenTelemetry Collector (tracing).
- **Alerting:** SLO burn-rate alerts instead of noisy CPU spikes.

## 8. Failure Scenarios
- **Pod Crash:** Kubernetes restarts pod; readiness probe pulls it out of ALB rotation.
- **Node Failure:** Pods reschedule to healthy nodes in other AZs; autoscaler replaces node.
- **AZ Outage:** ALB routes around dead AZ; RDS promotes standby; per-AZ NAT GW keeps surviving AZ online.
- **Redis Outage:** Graceful fallback to RDS read replicas with rate limiting/circuit breakers.
- **CI/CD Runner Failure:** Production stays running because ArgoCD/runtime is decoupled from CI builds.

## 9. Disaster Recovery
- **Targets:** RTO ~15-30 min, RPO ~5 min (regional outage).
- Automated RDS daily snapshots + PITR copied cross-region; **Velero** backups for Kubernetes resources; S3 Cross-Region Replication.
- Route 53 failover to warm-standby secondary region provisioned via Terraform.

## 10. Cost Optimization
- **Cut NAT Gateway Data-Transfer Costs:** Free **Gateway VPC Endpoints** for S3/DynamoDB, plus **Interface VPC Endpoints** for ECR, Secrets Manager, and CloudWatch Logs.
- **Compute:** Mix Savings Plans/On-Demand for baseline nodes and Spot Instances for stateless/batch workloads; right-size pod CPU/memory requests and limits.
- **Logs:** Retention tiers (7-14 days hot, archive older logs to S3 Glacier).
