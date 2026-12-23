# Day 83 — AWS Sprint: Weak Spots (Top 5 Refined Questions)

These are the top 5 AWS interview questions refined during the 50-question rapid-fire drill, formatted as crisp 3-bullet answers for fast verbal recall.

---

## 1. VPC & Networking: Gateway Endpoint vs. Interface Endpoint (PrivateLink)
* **Service Coverage:** Gateway Endpoints support only **S3 and DynamoDB** by adding a route table entry; Interface Endpoints use **AWS PrivateLink** (ENIs with private IPs) to connect to most other AWS services like ECR, Secrets Manager, and SSM.
* **Cost Difference:** Gateway Endpoints are **completely free** with no hourly or data processing charges, while Interface Endpoints charge per hour per AZ plus per-GB data processed.
* **Security Control:** Both keep traffic strictly inside the AWS network without traversing the public internet or NAT Gateway, but Interface Endpoints also allow attaching **Security Groups** for fine-grained access control.

## 2. IAM & Security: OIDC for GitHub Actions vs. IAM Access Keys (and IRSA for EKS)
* **No Long-Lived Credentials:** OIDC (OpenID Connect) lets GitHub Actions authenticate directly with AWS STS to obtain **short-lived temporary credentials**, eliminating the risk of leaked static IAM access keys in repository secrets.
* **Least Privilege via Trust Policy:** Access is restricted using IAM role trust policy conditions (e.g., matching a specific repository, branch, or environment) instead of broad user permissions.
* **Same Pattern in EKS (IRSA):** IAM Roles for Service Accounts (IRSA) applies the same OIDC federation concept inside Kubernetes so individual pods assume specific IAM roles without sharing node-level permissions.

## 3. Compute & Load Balancing: ALB vs. NLB (and Connection Draining)
* **Layer & Protocol:** **ALB (Layer 7)** handles HTTP/HTTPS traffic with host/path-based routing, TLS termination, and WAF integration; **NLB (Layer 4)** handles ultra-low-latency TCP/UDP traffic with static IPs and extreme throughput.
* **Health Checks:** ALB supports application-level HTTP status code checks (e.g., `200 OK` on `/health`), whereas NLB typically performs TCP/HTTP/HTTPS endpoint reachability checks.
* **Connection Draining (Deregistration Delay):** Before removing a target during scaling or deployment, the load balancer stops sending *new* requests and waits for *in-flight* requests to finish cleanly to avoid 5xx errors.

## 4. Storage & Databases: RDS Multi-AZ vs. Read Replicas
* **Core Purpose:** **Multi-AZ** is built for **High Availability (HA) and automatic failover** via synchronous replication to a standby instance in another AZ; **Read Replicas** are built for **read scaling** via asynchronous replication.
* **Traffic Handling:** In Multi-AZ (standard instance mode), the standby is not used for application reads during normal operations, while Read Replicas actively offload `SELECT` queries and reporting workloads.
* **Disaster Recovery:** Automated snapshots and **Point-in-Time Recovery (PITR)** complement both by letting you restore the database to any second within the retention window after accidental deletes or corruption.

## 5. Monitoring & Operations: CloudTrail vs. CloudWatch vs. VPC Flow Logs
* **CloudTrail (Who did what?):** Records **AWS API call history** (control-plane actions like who deleted an S3 bucket or modified a Security Group) for auditing, compliance, and security investigations.
* **CloudWatch (How is it performing?):** Tracks **operational metrics, application/system logs, and alarms** (CPU, memory, latency, 5xx errors) to detect issues and trigger Auto Scaling or alerts.
* **VPC Flow Logs (What traffic flowed?):** Captures **IP-level network metadata** (source/destination IP, port, protocol, `ACCEPT`/`REJECT`) at the VPC, subnet, or ENI level to troubleshoot connectivity and unexpected egress costs.
