# Day 82: Flagship Project Defense Sheets

---

## Project 1: Automated AWS CI/CD Pipeline (CodePipeline + Docker)

### 60-Second Executive Pitch
"I built an automated CI/CD pipeline on AWS using CodePipeline, CodeBuild, and Docker to eliminate manual deployment steps and reduce human error. Every push to GitHub triggers an automated build, containerization, and deployment to EC2/ECS with IAM least-privilege roles. The setup keeps deployments repeatable, traceable, and easy to roll back when a bad commit slips through."

### 8-Angle Deep-Dive
| # | Angle | Answer |
|---|---|---|
| 1 | **Business Requirement** | Replace slow, error-prone manual deployments with fast, repeatable releases and consistent environments. |
| 2 | **Architecture** | GitHub push → AWS CodePipeline → CodeBuild (build & test Docker image) → Image pushed to Registry → Deployed to target EC2/compute instance behind VPC security groups. |
| 3 | **Implementation** | Configured CodePipeline stages (Source, Build, Deploy), `buildspec.yml`, `Dockerfile`, and deployment scripts with environment-specific configs. |
| 4 | **Security** | Applied IAM least-privilege roles for CodePipeline and CodeBuild, avoided hardcoded AWS access keys, restricted Security Group ingress to required ports only, and used MFA on the AWS account. |
| 5 | **Monitoring & SLOs** | Monitored build/deploy status via CloudWatch Logs and CodePipeline execution history; verified app health with HTTP checks post-deploy. |
| 6 | **Failure Modes** | Failed builds stop at the CodeBuild stage before reaching production. Bad deployments can be recovered by redeploying the previous working image tag or artifact. |
| 7 | **Cost Awareness** | Biggest cost drivers are always-on EC2 instances, NAT Gateways, and retained build logs/artifacts. Controlled costs by staying within AWS Free Tier (`ap-southeast-2`), setting billing budgets, and tearing down lab resources after use. |
| 8 | **Trade-Offs** | For a 3-person startup, a single GitHub Actions workflow deploying directly to EC2/ECS is simpler and cheaper. For a 500-engineer enterprise, I'd add multi-account isolation, OIDC federation, automated canary rollbacks, and centralized SIEM logging. |

### 3 Tough Interview Follow-Up Questions
1. **Q: Why use AWS CodePipeline instead of just GitHub Actions?**
   **A:** CodePipeline integrates natively with IAM roles and AWS services without managing long-lived AWS credentials outside the cloud. It also keeps the entire pipeline state, artifacts, and audit trail inside AWS.
2. **Q: What happens if a deployment succeeds in the pipeline, but the app crashes 10 seconds later?**
   **A:** A pipeline green check only confirms the deploy step ran, not app health, so I rely on container health checks and CloudWatch logs to catch runtime crashes. From there, I roll back to the previous known-good image tag and inspect the crash logs before re-attempting.
3. **Q: How do you prevent secrets from leaking inside `buildspec.yml` or Docker images?**
   **A:** I never commit secrets to Git or bake them into Docker image layers; I inject them at runtime from a secret store like AWS SSM Parameter Store or Secrets Manager. I also verify repositories and Dockerfiles before pushing to public GitHub.

---

## Project 2: Production Kubernetes GitOps Platform (EKS + Terraform + ArgoCD)

### 60-Second Executive Pitch
"I designed and practiced a production-style Kubernetes platform combining Terraform modules, ArgoCD GitOps, Helm/Kustomize, and Prometheus/Grafana/Loki observability. Infrastructure is provisioned declaratively while ArgoCD keeps cluster state continuously synced with Git. I layered in RBAC, NetworkPolicies, Trivy scanning, Kyverno policies, and Vault-based secrets handling to keep security built in rather than bolted on."

### 8-Angle Deep-Dive
| # | Angle | Answer |
|---|---|---|
| 1 | **Business Requirement** | Achieve declarative, auditable infrastructure and continuous, low-risk application delivery with full observability and security guardrails. |
| 2 | **Architecture** | Developer pushes manifest/chart changes to Git → CI runs tests and Trivy image scan → ArgoCD detects drift and syncs changes into Kubernetes namespaces → Traffic flows through Ingress/Services to pods → Metrics/logs go to Prometheus, Grafana, and Loki. |
| 3 | **Implementation** | Built reusable Terraform modules with variables and lifecycle rules, packaged workloads with Helm/Kustomize, configured ArgoCD Applications, and deployed Prometheus, Grafana, Loki, and Alertmanager stacks. |
| 4 | **Security** | Enforced least privilege via Kubernetes RBAC, IAM/IRSA design for EKS workloads, Calico/Kubernetes NetworkPolicies, Trivy container hardening, Kyverno admission policies, and HashiCorp Vault for secret management. |
| 5 | **Monitoring & SLOs** | Used Prometheus metrics, Grafana dashboards, Loki logs, and Alertmanager routing (`InstanceDown` and SLO burn-rate alerts) to detect latency spikes, pod crashes, and resource pressure early. |
| 6 | **Failure Modes** | Tested `CrashLoopBackOff`, port conflicts, and Terraform drift/lock scenarios. Recovery relies on Git revert + ArgoCD self-heal for bad deploys, and readiness/liveness probes + ReplicaSets for pod/node failures. |
| 7 | **Cost Awareness** | Biggest cost drivers in EKS are worker nodes, NAT Gateways, Load Balancers, and high-cardinality logs/metrics. Controlled locally by practicing with lightweight `kind` clusters and cleaning up temporary namespaces immediately after labs. |
| 8 | **Trade-Offs** | For a 3-person startup, managing EKS, ArgoCD, Vault, and Kyverno adds unnecessary operational overhead—Docker Compose or a managed PaaS fits better. For a 500-engineer enterprise, I'd add multi-cluster fleet management, HA remote Terraform state with locking, and automated progressive delivery (Argo Rollouts). |

### 3 Tough Interview Follow-Up Questions
1. **Q: Why ArgoCD pull-based GitOps instead of GitHub Actions pushing directly with `kubectl apply`?**
   **A:** Pull-based GitOps keeps cluster credentials inside the cluster instead of exposing them to external CI runners. It also detects manual drift automatically and makes rollback as simple as a `git revert`.
2. **Q: What happens if Terraform state locks mid-pipeline?**
   **A:** I first verify that no other pipeline run is actively modifying infrastructure so I don't corrupt the state file. Once confirmed safe, I inspect the lock ID and run `terraform force-unlock <LOCK_ID>`, then re-run `terraform plan` to confirm state consistency.
3. **Q: How do you handle Kubernetes NetworkPolicies without accidentally breaking app traffic?**
   **A:** I start with default-deny in a test namespace and explicitly allow only required ingress/egress—especially DNS (port 53) and target service ports. Then I verify connectivity between pods before promoting the policy.
