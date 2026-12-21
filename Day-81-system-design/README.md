# Day 81: DevOps System Design & Architecture Framework (Interview Mode)

**Challenge:** 90 Days DevOps Challenge (DevOps Winter Arc)  
**Topic:** 10-Step Whiteboard Method, Trade-Offs & Failure Modeling  
**Mode:** 100% Offline Whiteboard Design (Zero AWS cost, zero local cluster load)

---

## Objective
Master the **10-step DevOps System Design interview framework** so you can design scalable, secure, and cost-aware cloud platforms from scratch under time pressure—without jumping straight into tool names.

---

## The 10-Step DevOps System Design Framework

| Step | Dimension | What to Clarify / State Out Loud |
| :--- | :--- | :--- |
| 1 | **Requirements** | Traffic scale (RPS), latency/availability SLOs (e.g., 99.95%), compliance, and team size |
| 2 | **Architecture** | High-level request flow: DNS -> CDN/WAF -> Load Balancer -> Compute -> Cache/DB |
| 3 | **Technology Choices** | Justify every tool (EKS vs. ECS, RDS vs. DynamoDB, ArgoCD vs. push CI) with trade-offs |
| 4 | **Scalability** | Stateless compute, HPA + Karpenter/Cluster Autoscaler, read replicas, caching |
| 5 | **Availability** | Multi-AZ deployment, health checks, PodDisruptionBudgets, zero-downtime rollouts |
| 6 | **Security** | Private subnets, TLS everywhere, least-privilege IAM/IRSA, RBAC, NetworkPolicies, Vault |
| 7 | **Monitoring** | Golden Signals, Prometheus/Grafana/Loki/OTel, SLO burn-rate alerting |
| 8 | **Failure Scenarios** | What happens when a Pod, node, AZ, NAT Gateway, or CI/CD runner fails |
| 9 | **Disaster Recovery** | Target RTO/RPO, automated backups, Velero/RDS snapshots, cross-region failover |
| 10 | **Cost Optimization** | Spot/Savings Plans, right-sizing requests/limits, VPC Endpoints to cut NAT egress, log retention |

---

## Deliverables Included in This Folder

### 1. `design1-ha-webapp.md` — Whiteboard Drill 1
**Highly Available Global E-Commerce Web App on AWS**
- **Targets:** 5,000 RPS peak traffic, 99.95% availability SLO, zero-downtime deployments, strict PCI-style network isolation.
- **Architecture Flow:** `Route 53 -> CloudFront + WAF -> Multi-AZ ALB -> Private EKS (HPA + PDB) -> ElastiCache Redis (Cluster Mode) -> Multi-AZ RDS PostgreSQL + Read Replicas + S3 (via VPC Endpoint)`.
- **Key Highlights:**
  - Single-AZ outage protection for checkout (`topologySpreadConstraints`, `PodDisruptionBudget`, RDS Multi-AZ standby, per-AZ NAT Gateways).
  - Secrets injection without hardcoded credentials (AWS Secrets Manager / Vault + External Secrets Operator + IRSA).
  - Cutting NAT Gateway data-transfer costs using Gateway VPC Endpoints (S3/DynamoDB) and Interface VPC Endpoints (ECR, Secrets Manager, CloudWatch Logs).

### 2. `design2-k8s-platform.md` — Whiteboard Drill 2
**100+ Microservices Multi-Team Amazon EKS Platform**
- **Tenant Isolation:** Namespace-per-team with `ResourceQuota`, `LimitRange`, RBAC `RoleBindings`, and default-deny `NetworkPolicies`.
- **GitOps Delivery:** Terraform (infra) -> GitHub Actions (build, Trivy scan, Cosign sign) -> ArgoCD (Helm/Kustomize overlays) -> Kyverno (admission signature verification).
- **Centralized Observability:** Prometheus + Grafana + Loki + OpenTelemetry Collector with standardized labels (`team`, `service`, `env`).
- **Extras Included:** 3 explicit trade-offs across both designs and a simplified architecture for a **3-engineer team** vs. 50 engineers.

---

## Key Interview Questions Reviewed

1. **First 4 clarifying questions for "Design a scalable platform on AWS":**
   - Expected traffic scale (RPS, read vs. write ratio) and growth projection?
   - Availability SLO and latency targets (e.g., 99.9% vs. 99.95%, p95 latency)?
   - Compliance, security, and data residency requirements (e.g., PCI, HIPAA)?
   - Team size, operational maturity, and budget constraints?

2. **Amazon ECS (Fargate) vs. Amazon EKS:**
   - Choose **ECS Fargate** for small teams wanting minimal operational overhead and AWS-native simplicity.
   - Choose **EKS** when you need Kubernetes portability, fine-grained isolation (`NetworkPolicy`, `ResourceQuota`), GitOps (ArgoCD), or a large multi-team microservices platform.

3. **Hidden single points of failure in a Multi-AZ setup:**
   - Single NAT Gateway in one AZ, single database primary without automatic failover, misconfigured DNS TTLs, or shared platform dependencies.

4. **Preventing a noisy microservice team from starving the cluster:**
   - Enforce per-namespace `ResourceQuota` and `LimitRange`, dedicated node groups for platform add-ons, and HPA limits.

5. **Top 3 causes of runaway AWS bills on EKS & how to prevent them:**
   - Over-provisioned Pod CPU/memory requests (fix with right-sizing + Karpenter consolidation).
   - High NAT Gateway data-transfer charges (fix with Gateway/Interface VPC Endpoints for S3, ECR, Secrets Manager).
   - Unbounded logs/metrics retention (fix with tiered retention policies and dropping noisy debug logs).

6. **Balancing strict security with developer velocity:**
   - Use golden-path Helm charts, automated GitOps CI/CD, and clear self-service guardrails (Kyverno/IRSA) so developers follow security defaults without manual tickets.

---

## Submission Checklist
- [x] `design1-ha-webapp.md` covering all 10 steps with an ASCII diagram
- [x] `design2-k8s-platform.md` covering all 10 steps for the 100+ microservices EKS platform
- [x] At least 3 explicit trade-offs listed across both designs
- [x] Explained how to simplify Design 2 for 3 engineers instead of 50
- [ ] Rehearse a 5-minute spoken walkthrough of Design 1 without reading notes

---

## Cleanup & Cost Note
No AWS resources, Docker containers, or local Kubernetes clusters were created for this session. **Total cloud cost: ₹0.**
