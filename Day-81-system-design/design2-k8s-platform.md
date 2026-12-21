# Design 2: 100+ Microservices Multi-Team Amazon EKS Platform

**Prompt:** Design a multi-team Amazon EKS platform hosting 100+ microservices with GitOps delivery, strong tenant isolation, centralized observability, and automated security guardrails.

## 1. Requirements & Assumptions
- **Scale:** 100+ microservices across ~10–15 product teams (~50 engineers total).
- **Platform Goals:** Self-service onboarding, strong blast-radius isolation (one team cannot break another), GitOps delivery, centralized observability, and automated security guardrails.
- **Availability Target:** 99.95% for critical tier-1 services; multi-AZ EKS cluster.
- **Compliance & Governance:** Signed container images only, least-privilege IAM, no direct `kubectl apply` to production.

## 2. High-Level Architecture

    Terraform (EKS, VPC, IAM/IRSA, Add-ons)
                  |
                  v
    Developers -> GitHub -> GitHub Actions (Build, Trivy Scan, Cosign Sign) -> Amazon ECR
                                                                                    |
                                                                                    v
    GitOps Repo (Helm / Kustomize Overlays) <---------------------------------------+
                  |
                  v
    ArgoCD (App-of-Apps) -> Kyverno (Verify Cosign Signatures + Policies)
                  |
                  v
    Amazon EKS Cluster (Multi-AZ, Karpenter Autoscaling)
     |-- Namespace: team-a (ResourceQuota, LimitRange, RBAC, NetworkPolicy)
     |-- Namespace: team-b (ResourceQuota, LimitRange, RBAC, NetworkPolicy)
     |-- Namespace: team-n (ResourceQuota, LimitRange, RBAC, NetworkPolicy)
     |-- Namespace: observability (Prometheus, Grafana, Loki, OTel Collector)
     |-- Namespace: security (Kyverno, Vault / External Secrets Operator)

## 3. Technology Choices & Trade-Offs
- **Infrastructure as Code — Terraform:** Provisions VPC, EKS, IAM/IRSA, and core add-ons reproducibly. *Trade-off:* State management and drift detection require discipline (remote S3 + DynamoDB locking).
- **Delivery — GitHub Actions + ArgoCD:** GitHub Actions handles CI (build/scan/sign); ArgoCD handles CD (pull-based GitOps reconciling Helm/Kustomize overlays). *Trade-off:* Slightly more initial setup than push-based CI, but stronger auditability and automatic drift recovery.
- **Policy Engine — Kyverno vs. OPA Gatekeeper:** Chosen **Kyverno** because policies are written in native Kubernetes YAML rather than Rego, making it faster for platform and app teams to maintain.
- **Autoscaling — Karpenter vs. Cluster Autoscaler:** Chosen **Karpenter** for faster bin-packing and right-sized node provisioning across 100+ varied microservices.

## 4. Scalability
- **Cluster Scaling:** Karpenter dynamically launches the right EC2 instance families (and Spot/On-Demand mixes) based on pending Pod requests.
- **Workload Scaling:** Standard Helm base charts enable HPA by default for stateless services.
- **Observability Scaling:** OpenTelemetry Collector buffers/batches telemetry; Prometheus uses retention limits or remote-write (e.g., Thanos/Mimir) as metric cardinality grows.

## 5. Availability
- **Multi-AZ EKS Worker Nodes:** Spread across 3 AZs with `topologySpreadConstraints` for critical services and ArgoCD itself.
- **Control-Plane Safety:** Managed EKS control plane across multiple AZs; dedicated node group for platform add-ons (ArgoCD, CoreDNS, Prometheus, Kyverno) so app spikes cannot evict core tooling.
- **Zero-Downtime Rollouts:** Readiness probes, PDBs, and ArgoCD automated sync/rollback on failed health checks.

## 6. Security & Tenant Isolation
- **Namespace-per-Team Isolation:**
  - `ResourceQuota`: Caps total CPU, memory, and Pod count per team so one noisy team cannot exhaust the cluster.
  - `LimitRange`: Enforces default CPU/memory `requests` and `limits` on every container.
  - **RBAC RoleBindings:** Teams only have permissions inside their own namespace; cluster-admin is restricted to the platform team.
  - **Default-Deny NetworkPolicies:** Block all cross-namespace traffic by default, allowing only explicit ingress/egress rules.
- **Supply Chain Security:** GitHub Actions scans images with Trivy and signs them with **Cosign**; **Kyverno** verifies Cosign signatures at admission and blocks unsigned or privileged containers.
- **Secrets:** AWS Secrets Manager / Vault synced via External Secrets Operator with IRSA.

## 7. Centralized Observability
- **Stack:** Prometheus (metrics), Grafana (dashboards), Loki (logs), and OpenTelemetry Collector (traces/metrics routing).
- **Standardized Labels:** Enforce `team`, `service`, and `env` labels on all Pods, metrics, and logs (validated by Kyverno) so each team gets filtered dashboards and alerts automatically.
- **Alert Routing:** Alertmanager routes alerts to the owning team's Slack/PagerDuty channel based on the `team` label.

## 8. Failure Scenarios
- **Noisy Team Spike:** `ResourceQuota` and `LimitRange` cap the team's namespace; other teams stay unaffected.
- **Bad Image Pushed:** Trivy or Kyverno blocks vulnerable/unsigned images before they run; if a bug passes, ArgoCD reverts to the last healthy Git commit.
- **ArgoCD Outage:** Running microservices continue serving traffic normally; only new deployments pause until ArgoCD recovers.
- **Node Failure:** Karpenter replaces the failed node and Kubernetes reschedules Pods across healthy AZs.

## 9. Disaster Recovery
- **Git as Source of Truth:** Entire platform state (clusters, add-ons, overlays, policies) can be rebuilt from Terraform + GitOps repos.
- **Backups:** Velero backs up cluster resources/PVCs to S3; RDS/Vault backups run on automated schedules with cross-region copies.
- **Targets:** RTO ~30–60 minutes for full cluster rebuild; RPO ~5–15 minutes for stateful data.

## 10. Cost Optimization
- **Compute:** Karpenter consolidation automatically removes underutilized nodes; Spot Instances for non-critical dev/staging and stateless workloads.
- **Right-Sizing:** `LimitRange` + VPA/dashboard reviews prevent over-requested CPU/memory across 100+ services.
- **Egress & Logs:** VPC Endpoints for ECR/S3/Secrets Manager to cut NAT costs; drop noisy debug logs and enforce Loki retention policies.

## 11. Explicit Trade-Offs (Across Design 1 & Design 2)
1. **EKS vs. ECS Fargate (Complexity vs. Control):** EKS adds upgrade and add-on overhead, but gives portability, Kubernetes-native isolation, and GitOps workflows needed for 100+ microservices.
2. **Per-AZ NAT Gateways (Cost vs. Availability):** Running one NAT Gateway per AZ costs more than a single NAT Gateway, but removes a major single point of failure during an AZ outage.
3. **Single-Region Multi-AZ vs. Active-Active Multi-Region (Simplicity vs. Extreme HA):** Active-active multi-region offers lower regional RTO, but adds high cost and database replication complexity; warm-standby + multi-AZ is more practical for a 99.95% SLO.

## 12. Simplifying Design 2 for 3 Engineers (Instead of 50)
If the company only had **3 engineers**, running this full EKS platform would be over-engineering. I would simplify it to:
- Use **Amazon ECS Fargate** (or a single lightweight EKS cluster with minimal add-ons) instead of managing complex multi-tenant node pools.
- Skip Vault, multi-namespace Kyverno Cosign gates, and full OTel tracing initially—use **AWS Secrets Manager**, managed **CloudWatch** logs/metrics, and simple **GitHub Actions** deployments.
- Add ArgoCD, Karpenter, and strict multi-team isolation later only when team count and deployment bottlenecks justify the overhead.
