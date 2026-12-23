# Day 83 — AWS Sprint: 5 Real-World Production Scenarios

Structured verbal-defense notes for the five evening production AWS scenarios, covering architecture, security, monitoring, and explicit engineering trade-offs.

---

## 1. Private EC2 to Third-Party Database (Static IP Allowlisting)
* **Architecture:** Place the EC2 instance in a private subnet and route outbound database traffic through a **NAT Gateway** in a public subnet attached to a static **Elastic IP (EIP)**[cite: 2]. For multi-AZ high availability, deploy one NAT Gateway with its own EIP per AZ and share all EIPs with the third-party vendor for allowlisting[cite: 2]. If the vendor supports it, prefer **AWS PrivateLink** or a **Site-to-Site VPN** instead of traversing the public internet[cite: 2].
* **Security:** Restrict the EC2 Security Group egress rules strictly to the vendor's database IP/CIDR and DB port[cite: 2]. Enforce **TLS** in transit and store database credentials in **AWS Secrets Manager** with rotation enabled[cite: 2].
* **Monitoring:** Monitor NAT Gateway CloudWatch metrics (`BytesOutToDestination`, `ErrorPortAllocation`, `ActiveConnectionCount`) and enable VPC Flow Logs to verify traffic reaches only the approved destination IP.
* **Trade-offs:**
  * **Cost vs. High Availability:** Running one NAT Gateway per AZ avoids a single point of failure (SPOF) across AZs[cite: 2], but multiplies hourly and data-processing costs compared to a single shared NAT Gateway.
  * **Complexity vs. Security:** Site-to-Site VPN or PrivateLink improves security by avoiding public internet routing[cite: 2], but adds setup, negotiation, and maintenance overhead with the third-party vendor.

---

## 2. Zero-Bastion SSH Access
* **Architecture:** Remove public bastion hosts and keep port 22 closed on all Security Groups[cite: 2]. Install the SSM Agent (pre-installed on most modern Amazon Linux/Ubuntu AMIs) and use **AWS Systems Manager Session Manager** to establish interactive shell sessions over outbound HTTPS (port 443)[cite: 2]. For private subnets without NAT Gateway, deploy **VPC Interface Endpoints** (`ssm`, `ssmmessages`, `ec2messages`)[cite: 2].
* **Security:** Attach an IAM Instance Profile with `AmazonSSMManagedInstanceCore` to the EC2 instances[cite: 2]. Grant engineers least-privilege IAM permissions to start sessions only on tagged instances, with MFA enforced.
* **Monitoring:** Enable **CloudTrail** data/management event logging for all session API calls[cite: 2], and stream Session Manager shell output logs to CloudWatch Logs or an encrypted S3 bucket for full auditability.
* **Trade-offs:**
  * **Cost vs. Security:** VPC Interface Endpoints remove the need for a public NAT Gateway or bastion host, saving management effort and attack surface, though each Interface Endpoint carries hourly AZ charges.
  * **Operational Simplicity vs. IAM Complexity:** Session Manager eliminates SSH key rotation and port 22 exposure, but requires careful IAM policy and endpoint configuration up front.

---

## 3. Sudden NAT Gateway Bill Spike (+$1,200/month)
* **Architecture & Root Cause Investigation:** Enable and query **VPC Flow Logs** (using CloudWatch Logs Insights or Athena) to identify the top source ENIs, destination IPs, and ports driving egress volume[cite: 2]. Common culprits include heavy S3/DynamoDB access, frequent ECR image pulls, or cross-AZ traffic routing through a single NAT Gateway[cite: 2].
* **Fix:**
  * Create free **Gateway VPC Endpoints** for **S3 and DynamoDB** so traffic bypasses the NAT Gateway entirely[cite: 2].
  * Add **Interface VPC Endpoints** for high-volume AWS services like **ECR** (`ecr.api`, `ecr.dkr`) if container image pulls dominate traffic[cite: 2].
  * Ensure each AZ's private subnet routes to a **local NAT Gateway in the same AZ** to eliminate cross-AZ data transfer charges[cite: 2].
* **Security:** Keep traffic inside the AWS backbone using VPC endpoints and restrict endpoint policies to allow access only to required buckets or repositories.
* **Monitoring:** Set up **AWS Budgets** and **CloudWatch Billing Alarms** on `BytesOutToDestination` / `BytesInFromSource` per NAT Gateway to catch abnormal spikes within hours instead of at month-end.
* **Trade-offs:**
  * **Cost vs. Coverage:** Gateway Endpoints for S3/DynamoDB are free and give immediate ROI, while Interface Endpoints for ECR/Secrets Manager incur hourly AZ fees—so they only save money when data-processing charges exceed the hourly endpoint cost.
  * **Simplicity vs. Efficiency:** Local NAT Gateways per AZ prevent cross-AZ data fees and improve resilience, but add slightly more route table complexity and fixed hourly cost per AZ.

---

## 4. ALB 504 Gateway Timeout During Traffic Surge (EC2 CPU at 40%)
* **Architecture & Diagnosis:** A 504 with only 40% EC2 CPU usually signals a **downstream bottleneck or timeout mismatch**, not CPU saturation[cite: 2]. Investigate:
  * Slow backend SQL queries or **RDS connection pool exhaustion**[cite: 2].
  * **ALB idle timeout** (default 60s) expiring before the application finishes processing, or **keep-alive timeout mismatch** between ALB and the app server[cite: 2].
  * **Auto Scaling Group (ASG) scaling lag** if CPU-based scaling didn't trigger during I/O-bound latency spikes[cite: 2].
* **Fix:** Tune application keep-alive timeouts to be slightly *higher* than ALB idle timeout, add DB read replicas or connection pooling (e.g., RDS Proxy), optimize slow queries/add caching (ElastiCache Redis), and switch ASG scaling to **Target Tracking on ALB `RequestCountPerTarget` or latency** instead of CPU alone.
* **Security:** Keep WAF rate-limiting enabled on the ALB to filter abusive surge traffic while legitimate marketing campaign users proceed normally.
* **Monitoring:** Track ALB `HTTPCode_ELB_504_Count`, `TargetResponseTime`, RDS `DatabaseConnections`, `ReadLatency`, and application slow-query logs in CloudWatch.
* **Trade-offs:**
  * **Cost vs. Resilience:** Adding RDS Proxy, caching, or pre-warmed ASG capacity increases baseline infrastructure cost, but prevents outages and 504 timeouts during high-value traffic spikes.
  * **Availability vs. Strict Timeouts:** Raising ALB timeouts temporarily buys time for slow requests, yet risks tying up worker threads and worsening queue buildup during severe downstream slowdowns.

---

## 5. Accidental S3 Bucket Deletion / Ransomware Risk (Financial Audit Logs)
* **Architecture:** Enable **S3 Block Public Access** at both the account and bucket level, turn on **S3 Versioning**, and configure **S3 Object Lock in Compliance mode** so that no user—including the root account or an IAM admin—can delete or overwrite objects before the retention period expires[cite: 2]. Set up **Cross-Account Replication (CRR)** to a separate, isolated backup/security AWS account for disaster recovery[cite: 2].
* **Security:** Encrypt all objects using a **KMS Customer Managed Key (CMK)** with key rotation enabled[cite: 2]. Apply strict least-privilege bucket policies enforcing HTTPS-only access and explicit `Deny` rules against unencrypted uploads or policy tampering.
* **Monitoring:** Log all S3 data events via **CloudTrail**, enable **AWS Config** compliance rules (checking public access, versioning, encryption), and trigger CloudWatch Alarms on any unauthorized access denials or policy change attempts.
* **Trade-offs:**
  * **Immutability vs. Flexibility:** Object Lock in **Compliance mode** provides maximum protection against ransomware and insider deletion, but cannot be shortened or bypassed—even for genuine mistakes—until the retention timer expires.
  * **Cost vs. Durability:** Versioning, Object Lock, and cross-account replication significantly increase S3 storage and replication costs, but are generally necessary to meet strict financial compliance and recovery requirements.
