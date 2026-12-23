# Day 83 — AWS Sprint: Revision, 50 Questions & 5 Real-World Scenarios

Part of the **90 Days of DevOps Challenge (DevOps Winter Arc — Interview Sprint)**.

This day marks the transition into the final **Interview Sprint (85% interview preparation)** with **zero new tools** and **zero cloud charges**. The focus is rapid technical recall, structured verbal defense (under strict time limits), and real-world AWS architecture trade-offs completed 100% offline.

---

## 🎯 Objectives

* Revise core AWS services across networking, security, compute, storage, databases, monitoring, and cost drivers.
* Complete a **50-question AWS rapid-fire drill** out loud (max 90 seconds per answer) covering 5 core interview pillars.
* Refine weak spots into crisp 3-bullet answers (`weak-spots.md`).
* Whiteboard and verbally defend **5 real-world production AWS scenarios** (3 minutes each), explicitly covering architecture, security, monitoring, and at least **two trade-offs** per scenario (`aws-scenarios.md`).
* Complete everything offline with **$0.00 AWS billing impact**.

---

## 🗓️ Sprint Schedule (No New Technologies)

| Session | Duration | Target Output |
| :--- | :--- | :--- |
| **Morning — AWS Revision** | 60 min | Review VPC, IAM, EC2, ALB/NLB, EKS, S3, RDS, Route 53, CloudWatch, and cost drivers |
| **Afternoon — 50-Question Drill** | 90 min | Answer 50 AWS interview questions out loud (max 90s each); log weak spots |
| **Evening — 5 Real-World Scenarios** | 60 min | Defend 5 production AWS scenarios including security, HA, monitoring, and trade-offs |

---

## 📁 Folder Structure

```text
day83-aws-sprint/
├── README.md          # Complete Day 83 overview, coverage matrix, weak spots & scenarios
├── weak-spots.md      # Top 5 refined AWS interview questions (3-bullet format)
└── aws-scenarios.md   # Structured answers & trade-offs for 5 production scenarios
```

---

## 🧠 50-Question AWS Coverage Matrix

Ten questions were practiced out loud across each of the five core AWS interview pillars:

### 1. VPC & Networking (10 Qs)
* CIDR sizing and IP planning
* Public vs. private subnets
* Internet Gateway (IGW) vs. NAT Gateway
* Route Tables and traffic flow
* Security Groups vs. Network ACLs (NACLs)
* VPC Peering vs. Transit Gateway
* Gateway Endpoints vs. Interface Endpoints
* AWS PrivateLink
* Route 53 routing policies (Simple, Weighted, Latency, Failover, Geolocation)

### 2. IAM & Security (10 Qs)
* IAM Roles vs. IAM Users
* AWS STS `AssumeRole`
* OIDC federation for GitHub Actions
* IRSA (IAM Roles for Service Accounts) for Amazon EKS
* Resource-based vs. identity-based policies
* Explicit `Deny` precedence in policy evaluation
* AWS KMS encryption (CMK vs. AWS managed keys)
* Secrets Manager vs. SSM Parameter Store

### 3. Compute & Load Balancing (10 Qs)
* EC2 Launch Templates
* Auto Scaling Groups (Target Tracking vs. Step Scaling)
* Application Load Balancer (ALB) vs. Network Load Balancer (NLB)
* Target group health checks
* Connection draining (deregistration delay)
* Spot vs. On-Demand vs. Savings Plans
* EKS Managed Node Groups vs. AWS Fargate

### 4. Storage & Databases (10 Qs)
* S3 storage classes and lifecycle policies
* S3 Versioning and Object Lock
* EBS volume types (`gp3` vs. `io2`)
* EFS vs. EBS
* RDS Multi-AZ vs. Read Replicas
* Automated snapshots and Point-in-Time Recovery (PITR)

### 5. Monitoring & Operations (10 Qs)
* CloudWatch Metrics, Logs, and Alarms
* AWS CloudTrail audit logs
* VPC Flow Logs
* AWS Config compliance tracking
* Systems Manager Session Manager (replacing bastion hosts)
* AWS Organizations and Service Control Policies (SCPs)

---

## 📝 Top 5 Refined Weak-Spot Questions (`weak-spots.md`)

These are the top 5 AWS interview questions refined during the 50-question rapid-fire drill, formatted as crisp 3-bullet answers for fast verbal recall.

### 1. VPC & Networking: Gateway Endpoint vs. Interface Endpoint (PrivateLink)
* **Service Coverage:** Gateway Endpoints support only **S3 and DynamoDB** by adding a route table entry; Interface Endpoints use **AWS PrivateLink** (ENIs with private IPs) to connect to most other AWS services like ECR, Secrets Manager, and SSM.
* **Cost Difference:** Gateway Endpoints are **completely free** with no hourly or data processing charges, while Interface Endpoints charge per hour per AZ plus per-GB data processed.
* **Security Control:** Both keep traffic strictly inside the AWS network without traversing the public internet or NAT Gateway, but Interface Endpoints also allow attaching **Security Groups** for fine-grained access control.

### 2. IAM & Security: OIDC for GitHub Actions vs. IAM Access Keys (and IRSA for EKS)
* **No Long-Lived Credentials:** OIDC (OpenID Connect) lets GitHub Actions authenticate directly with AWS STS to obtain **short-lived temporary credentials**, eliminating the risk of leaked static IAM access keys in repository secrets.
* **Least Privilege via Trust Policy:** Access is restricted using IAM role trust policy conditions (e.g., matching a specific repository, branch, or environment) instead of broad user permissions.
* **Same Pattern in EKS (IRSA):** IAM Roles for Service Accounts (IRSA) applies the same OIDC federation concept inside Kubernetes so individual pods assume specific IAM roles without sharing node-level permissions.

### 3. Compute & Load Balancing: ALB vs. NLB (and Connection Draining)
* **Layer & Protocol:** **ALB (Layer 7)** handles HTTP/HTTPS traffic with host/path-based routing, TLS termination, and WAF integration; **NLB (Layer 4)** handles ultra-low-latency TCP/UDP traffic with static IPs and extreme throughput.
* **Health Checks:** ALB supports application-level HTTP status code checks (e.g., `200 OK` on `/health`), whereas NLB typically performs TCP/HTTP/HTTPS endpoint reachability checks.
* **Connection Draining (Deregistration Delay):** Before removing a target during scaling or deployment, the load balancer stops sending *new* requests and waits for *in-flight* requests to finish cleanly to avoid 5xx errors.

### 4. Storage & Databases: RDS Multi-AZ vs. Read Replicas
* **Core Purpose:** **Multi-AZ** is built for **High Availability (HA) and automatic failover** via synchronous replication to a standby instance in another AZ; **Read Replicas** are built for **read scaling** via asynchronous replication.
* **Traffic Handling:** In Multi-AZ (standard instance mode), the standby is not used for application reads during normal operations, while Read Replicas actively offload `SELECT` queries and reporting workloads.
* **Disaster Recovery:** Automated snapshots and **Point-in-Time Recovery (PITR)** complement both by letting you restore the database to any second within the retention window after accidental deletes or corruption.

### 5. Monitoring & Operations: CloudTrail vs. CloudWatch vs. VPC Flow Logs
* **CloudTrail (Who did what?):** Records **AWS API call history** (control-plane actions like who deleted an S3 bucket or modified a Security Group) for auditing, compliance, and security investigations.
* **CloudWatch (How is it performing?):** Tracks **operational metrics, application/system logs, and alarms** (CPU, memory, latency, 5xx errors) to detect issues and trigger Auto Scaling or alerts.
* **VPC Flow Logs (What traffic flowed?):** Captures **IP-level network metadata** (source/destination IP, port, protocol, `ACCEPT`/`REJECT`) at the VPC, subnet, or ENI level to troubleshoot connectivity and unexpected egress costs.

---

## 🏗️ 5 Real-World Production Scenarios (`aws-scenarios.md`)

Structured verbal-defense notes for the five evening production AWS scenarios, covering architecture, security, monitoring, and explicit engineering trade-offs.

### 1. Private EC2 to Third-Party Database (Static IP Allowlisting)
* **Architecture:** Place the EC2 instance in a private subnet and route outbound database traffic through a **NAT Gateway** in a public subnet attached to a static **Elastic IP (EIP)**. For multi-AZ high availability, deploy one NAT Gateway with its own EIP per AZ and share all EIPs with the third-party vendor for allowlisting. If the vendor supports it, prefer **AWS PrivateLink** or a **Site-to-Site VPN** instead of traversing the public internet.
* **Security:** Restrict the EC2 Security Group egress rules strictly to the vendor's database IP/CIDR and DB port. Enforce **TLS** in transit and store database credentials in **AWS Secrets Manager** with rotation enabled.
* **Monitoring:** Monitor NAT Gateway CloudWatch metrics (`BytesOutToDestination`, `ErrorPortAllocation`, `ActiveConnectionCount`) and enable VPC Flow Logs to verify traffic reaches only the approved destination IP.
* **Trade-offs:**
  * **Cost vs. High Availability:** Running one NAT Gateway per AZ avoids a single point of failure (SPOF) across AZs, but multiplies hourly and data-processing costs compared to a single shared NAT Gateway.
  * **Complexity vs. Security:** Site-to-Site VPN or PrivateLink improves security by avoiding public internet routing, but adds setup, negotiation, and maintenance overhead with the third-party vendor.

### 2. Zero-Bastion SSH Access
* **Architecture:** Remove public bastion hosts and keep port 22 closed on all Security Groups. Install the SSM Agent (pre-installed on most modern Amazon Linux/Ubuntu AMIs) and use **AWS Systems Manager Session Manager** to establish interactive shell sessions over outbound HTTPS (port 443). For private subnets without NAT Gateway, deploy **VPC Interface Endpoints** (`ssm`, `ssmmessages`, `ec2messages`).
* **Security:** Attach an IAM Instance Profile with `AmazonSSMManagedInstanceCore` to the EC2 instances. Grant engineers least-privilege IAM permissions to start sessions only on tagged instances, with MFA enforced.
* **Monitoring:** Enable **CloudTrail** data/management event logging for all session API calls, and stream Session Manager shell output logs to CloudWatch Logs or an encrypted S3 bucket for full auditability.
* **Trade-offs:**
  * **Cost vs. Security:** VPC Interface Endpoints remove the need for a public NAT Gateway or bastion host, saving management effort and attack surface, though each Interface Endpoint carries hourly AZ charges.
  * **Operational Simplicity vs. IAM Complexity:** Session Manager eliminates SSH key rotation and port 22 exposure, but requires careful IAM policy and endpoint configuration up front.

### 3. Sudden NAT Gateway Bill Spike (+$1,200/month)
* **Architecture & Root Cause Investigation:** Enable and query **VPC Flow Logs** (using CloudWatch Logs Insights or Athena) to identify the top source ENIs, destination IPs, and ports driving egress volume. Common culprits include heavy S3/DynamoDB access, frequent ECR image pulls, or cross-AZ traffic routing through a single NAT Gateway.
* **Fix:**
  * Create free **Gateway VPC Endpoints** for **S3 and DynamoDB** so traffic bypasses the NAT Gateway entirely.
  * Add **Interface VPC Endpoints** for high-volume AWS services like **ECR** (`ecr.api`, `ecr.dkr`) if container image pulls dominate traffic.
  * Ensure each AZ's private subnet routes to a **local NAT Gateway in the same AZ** to eliminate cross-AZ data transfer charges.
* **Security:** Keep traffic inside the AWS backbone using VPC endpoints and restrict endpoint policies to allow access only to required buckets or repositories.
* **Monitoring:** Set up **AWS Budgets** and **CloudWatch Billing Alarms** on `BytesOutToDestination` / `BytesInFromSource` per NAT Gateway to catch abnormal spikes within hours instead of at month-end.
* **Trade-offs:**
  * **Cost vs. Coverage:** Gateway Endpoints for S3/DynamoDB are free and give immediate ROI, while Interface Endpoints for ECR/Secrets Manager incur hourly AZ fees—so they only save money when data-processing charges exceed the hourly endpoint cost.
  * **Simplicity vs. Efficiency:** Local NAT Gateways per AZ prevent cross-AZ data fees and improve resilience, but add slightly more route table complexity and fixed hourly cost per AZ.

### 4. ALB 504 Gateway Timeout During Traffic Surge (EC2 CPU at 40%)
* **Architecture & Diagnosis:** A 504 with only 40% EC2 CPU usually signals a **downstream bottleneck or timeout mismatch**, not CPU saturation. Investigate:
  * Slow backend SQL queries or **RDS connection pool exhaustion**.
  * **ALB idle timeout** (default 60s) expiring before the application finishes processing, or **keep-alive timeout mismatch** between ALB and the app server.
  * **Auto Scaling Group (ASG) scaling lag** if CPU-based scaling didn't trigger during I/O-bound latency spikes.
* **Fix:** Tune application keep-alive timeouts to be slightly *higher* than ALB idle timeout, add DB read replicas or connection pooling (e.g., RDS Proxy), optimize slow queries/add caching (ElastiCache Redis), and switch ASG scaling to **Target Tracking on ALB `RequestCountPerTarget` or latency** instead of CPU alone.
* **Security:** Keep WAF rate-limiting enabled on the ALB to filter abusive surge traffic while legitimate marketing campaign users proceed normally.
* **Monitoring:** Track ALB `HTTPCode_ELB_504_Count`, `TargetResponseTime`, RDS `DatabaseConnections`, `ReadLatency`, and application slow-query logs in CloudWatch.
* **Trade-offs:**
  * **Cost vs. Resilience:** Adding RDS Proxy, caching, or pre-warmed ASG capacity increases baseline infrastructure cost, but prevents outages and 504 timeouts during high-value traffic spikes.
  * **Availability vs. Strict Timeouts:** Raising ALB timeouts temporarily buys time for slow requests, yet risks tying up worker threads and worsening queue buildup during severe downstream slowdowns.

### 5. Accidental S3 Bucket Deletion / Ransomware Risk (Financial Audit Logs)
* **Architecture:** Enable **S3 Block Public Access** at both the account and bucket level, turn on **S3 Versioning**, and configure **S3 Object Lock in Compliance mode** so that no user—including the root account or an IAM admin—can delete or overwrite objects before the retention period expires. Set up **Cross-Account Replication (CRR)** to a separate, isolated backup/security AWS account for disaster recovery.
* **Security:** Encrypt all objects using a **KMS Customer Managed Key (CMK)** with key rotation enabled. Apply strict least-privilege bucket policies enforcing HTTPS-only access and explicit `Deny` rules against unencrypted uploads or policy tampering.
* **Monitoring:** Log all S3 data events via **CloudTrail**, enable **AWS Config** compliance rules (checking public access, versioning, encryption), and trigger CloudWatch Alarms on any unauthorized access denials or policy change attempts.
* **Trade-offs:**
  * **Immutability vs. Flexibility:** Object Lock in **Compliance mode** provides maximum protection against ransomware and insider deletion, but cannot be shortened or bypassed—even for genuine mistakes—until the retention timer expires.
  * **Cost vs. Durability:** Versioning, Object Lock, and cross-account replication significantly increase S3 storage and replication costs, but are generally necessary to meet strict financial compliance and recovery requirements.

---

## ✅ Submission Checklist

* [x] Completed the 50-question AWS coverage matrix review across all 5 pillars.
* [x] Documented the top 5 refined weak-spot questions (3-bullet format).
* [x] Documented concise, structured answers for all 5 Evening Scenarios.
* [x] Included at least **two explicit trade-offs** (cost, complexity, or availability) per scenario.
* [x] Verified zero AWS resources created and zero cloud charges incurred.
* [ ] Re-review weak-spot questions once before closing the day.

---

## 💰 Cleanup, Cost & Safety Note

* **Mode:** 100% offline interview sprint.
* **AWS Resources Created:** None.
* **Estimated Cost:** `$0.00`.

> *Think in trade-offs. Speak with structure. Own the cloud.*
