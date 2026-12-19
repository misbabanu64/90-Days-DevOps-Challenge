# Day 76 — Interview Mode: AWS Networking, IAM & High Availability Scenarios

**Assignment:** Cloud Architecture Defense, Policy Auditing & Failure Modes  
**Mode:** 100% Offline (Zero AWS resources provisioned, zero cloud charges)  
**Folder:** `day76-aws-scenarios`

---

## Objective

Master AWS interview scenarios covering VPC routing, private connectivity, least-privilege IAM, and multi-AZ high availability. Complete two offline architecture design and policy-audit drills without provisioning any billable AWS infrastructure.

---

## 1. Core AWS Revision Checklist

- **VPC & Networking:** Public vs. private subnets, Route Tables, Internet Gateway (IGW), NAT Gateway (per-AZ High Availability), VPC Endpoints (Gateway vs. Interface), and VPC Peering vs. Transit Gateway.
- **Traffic Security:** Security Groups (stateful, allow-only, instance/ENI level) vs. Network ACLs (stateless, allow & deny, rule-order evaluated, subnet level).
- **IAM & Identity:** IAM Roles vs. IAM Users, `sts:AssumeRole` / STS short-lived credentials, OIDC for GitHub Actions, and IRSA (IAM Roles for Service Accounts) for EKS Pods.
- **Compute & Load Balancing:** Application Load Balancer (Layer 7 path/host routing, health checks) vs. Network Load Balancer (Layer 4 ultra-low latency, static IP), and Auto Scaling Groups across multiple Availability Zones.
- **Storage & Databases:** S3 encryption, versioning, and Block Public Access; RDS Multi-AZ (high availability failover) vs. Read Replicas (read scaling).

---

## 2. Scenario Drill 1 — Private EC2 to Third-Party Database (`scenario-networking.md`)

**Prompt:** *"An application running on EC2 instances in private subnets must connect to an external third-party database that only accepts connections from allowlisted static IP addresses. Design the solution and state your trade-offs."*

### Architecture Flow
- **Compute Layer:** Deploy EC2 instances in **private subnets across two Availability Zones (AZs)** with no public IP addresses assigned.
- **Outbound Routing:** Configure the private subnet Route Tables to send outbound traffic (`0.0.0.0/0` or the specific destination database CIDR) through a **NAT Gateway** located in the **public subnets**.
- **Static Identity:** Attach a static **Elastic IP (EIP)** to each NAT Gateway so the third-party database provider can allowlist the exact static IP address(es).

### Enterprise Alternatives
If the third-party provider supports private connectivity, avoid routing traffic over the public internet by using:
- **AWS PrivateLink** (private endpoint connectivity for supported services)
- **Site-to-Site VPN** (encrypted IPsec tunnel)
- **AWS Direct Connect** (dedicated private fiber connection)

### Security & Secrets Controls
- **Security Group Egress:** Restrict outbound rules strictly to the exact third-party database IP/CIDR and port (e.g., TCP `5432` for PostgreSQL or `3306` for MySQL).
- **Encryption in Transit:** Enforce **TLS** for all database connections.
- **Secrets Management:** Fetch database credentials dynamically from **AWS Secrets Manager** using an **IAM Instance Profile** instead of hardcoding secrets.

### Trade-Offs (Cost vs. High Availability)
- **NAT Gateway Costs:** NAT Gateways incur both an **hourly charge** and **per-GB data-processing charges**.
- **Single vs. Multi-AZ NAT:** Deploying **one NAT Gateway per AZ** eliminates a single point of failure (SPOF) and avoids cross-AZ data transfer costs, but it doubles the hourly NAT cost and requires the third-party provider to **allowlist two static Elastic IPs**.

### Output Screenshot
![Scenario Drill 1 - Networking](./screenshots/01-scenario-networking.png)

---

## 3. Scenario Drill 2 — Fix an Over-Permissioned IAM Policy (`fixed-iam-policy.json`)

**Flawed Requirement:** The original policy granted `"Action": "s3:*"` on `"Resource": "*"`. The application only needs to read and upload objects inside a single bucket named `company-orders-prod` under the `invoices/` prefix, and list only that prefix.

### Fixes Applied
- Replaced wildcard `s3:*` with explicit `s3:GetObject` and `s3:PutObject` permissions scoped to `arn:aws:s3:::company-orders-prod/invoices/*`.
- Added `s3:ListBucket` on `arn:aws:s3:::company-orders-prod` with a `StringLike` condition restricting `s3:prefix` to `invoices` and `invoices/*`.
- Added an explicit `Deny` statement enforcing HTTPS (`aws:SecureTransport: "false"`).

### Hardened Policy (`fixed-iam-policy.json`)
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowInvoicesReadWrite",
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject"
      ],
      "Resource": "arn:aws:s3:::company-orders-prod/invoices/*"
    },
    {
      "Sid": "AllowListInvoicesPrefixOnly",
      "Effect": "Allow",
      "Action": "s3:ListBucket",
      "Resource": "arn:aws:s3:::company-orders-prod",
      "Condition": {
        "StringLike": {
          "s3:prefix": [
            "invoices",
            "invoices/*"
          ]
        }
      }
    },
    {
      "Sid": "DenyInsecureTransport",
      "Effect": "Deny",
      "Action": "s3:*",
      "Resource": [
        "arn:aws:s3:::company-orders-prod",
        "arn:aws:s3:::company-orders-prod/*"
      ],
      "Condition": {
        "Bool": {
          "aws:SecureTransport": "false"
        }
      }
    }
  ]
}
```

### Output Screenshot
![Scenario Drill 2 - Fixed IAM Policy](./screenshots/02-fixed-iam-policy.png)

---

## 4. Multi-AZ 3-Tier AWS Architecture Diagram

```text
                        [ Internet Users ]
                                |
                                v
                     [ Internet Gateway (IGW) ]
                                |
            +-------------------+-------------------+
            |                                       |
   +--------v--------+                     +--------v--------+
   |  Public Subnet  |                     |  Public Subnet  |
   |     (AZ-a)      |                     |     (AZ-b)      |
   |   [   ALB   ]   |                     |   [   ALB   ]   |
   |  [NAT Gateway]  |                     |  [NAT Gateway]  |
   +--------+--------+                     +--------+--------+
            |                                       |
            v                                       v
   +-----------------+                     +-----------------+
   | Private Subnet  |                     | Private Subnet  |
   |     (AZ-a)      |                     |     (AZ-b)      |
   |  [ App EC2 ]    |<--- Auto Scaling -->|  [ App EC2 ]    |
   |    (ASG)        |       Group         |    (ASG)        |
   +--------+--------+                     +--------+--------+
            |                                       |
            v                                       v
   +-----------------+                     +-----------------+
   | Private DB Sub  |   Synchronous Rep.  | Private DB Sub  |
   |     (AZ-a)      |-------------------->|     (AZ-b)      |
   | [ RDS Primary ] |     (Failover)      | [ RDS Standby ] |
   +-----------------+                     +-----------------+
```

---

## 5. Gateway VPC Endpoint vs. Interface VPC Endpoint (PrivateLink)

| Feature | Gateway VPC Endpoint | Interface VPC Endpoint (AWS PrivateLink) |
| :--- | :--- | :--- |
| **Supported Services** | Amazon S3 and DynamoDB only | Most AWS services (ECR, Secrets Manager, CloudWatch, SQS, etc.) and custom partner services |
| **How It Works** | Adds a target entry (prefix list) to the VPC Route Table | Creates an Elastic Network Interface (ENI) with a private IP inside the subnet |
| **Cost** | Free (no hourly or data-processing charges) | Hourly charge plus per-GB data-processing charges |
| **Security Controls** | Endpoint Policy (IAM) | Security Groups + Endpoint Policy (IAM) |
| **On-Premises / Peering Access** | VPC-local only (not accessible directly over VPN/DX) | Accessible across VPN, Direct Connect, and VPC Peering |

---

## 6. AWS Troubleshooting Quick-Reference Table

| Failure Symptom | First Checks in Order | Common Root Cause |
| :--- | :--- | :--- |
| **ALB Returns 502 / 503 / 504** | Target Group health checks → EC2 Security Group → App logs | Health check path returns non-200, SG blocks ALB port, or backend timeout |
| **Private EC2 Cannot Reach Internet** | Subnet Route Table → NAT Gateway state → NACL egress/ephemeral ports | Missing `0.0.0.0/0 -> nat-xxx` route or NAT placed in a private subnet by mistake |
| **EKS Pod Gets S3 Access Denied** | Pod ServiceAccount annotation → IAM Role Trust Policy → Permission Policy | Missing OIDC trust condition for namespace/SA or missing KMS key decrypt permission |
| **RDS Connection Timeout** | RDS Security Group → Subnet routing → Public accessibility flag | RDS SG does not allow inbound DB port from the App Security Group ID |

---

## 7. Interview Questions & Key Answers

1. **What is the difference between a Security Group and a Network ACL (NACL), and when would you use a NACL?**  
   Security Groups are **stateful** (return traffic is automatically allowed), support **allow rules only**, and operate at the **instance/ENI level**. NACLs are **stateless** (both inbound and outbound traffic must be explicitly allowed), support both **allow and deny rules** evaluated in rule-number order, and operate at the **subnet level**. Use a NACL when you need explicit subnet-wide deny rules (e.g., blocking a malicious IP/CIDR block).

2. **Why should application servers sit in private subnets while the Application Load Balancer sits in public subnets?**  
   Placing application servers in private subnets eliminates direct exposure to the public internet and drastically reduces the attack surface. Only the ALB sits in public subnets to accept user traffic, terminate TLS, perform Layer 7 routing/health checks, and securely forward requests to the backend instances.

3. **How does IAM Role assumption (`sts:AssumeRole`) work, and why is OIDC preferred over long-lived IAM access keys in GitHub Actions?**  
   `sts:AssumeRole` checks the role's trust policy and, if authorized, issues **short-lived temporary credentials** (Access Key ID, Secret Key, and Session Token). OIDC removes the need to store static, long-lived AWS access keys in GitHub Secrets, reducing credential-leak risk and manual rotation overhead.

4. **What is the difference between RDS Multi-AZ and RDS Read Replicas—which provides High Availability and which provides read scaling?**  
   - **RDS Multi-AZ** uses **synchronous replication** to a standby instance in another AZ and provides **High Availability (automatic failover)**.  
   - **RDS Read Replicas** use **asynchronous replication** and provide **read scaling** by offloading read-heavy queries.

5. **Your ALB target group shows all instances as Unhealthy, even though the app responds locally on EC2. Walk through your debugging order.**  
   1. Verify the Target Group health check path, port, protocol, and expected HTTP status code (e.g., `200`).  
   2. Confirm the EC2 Security Group allows inbound traffic on the application port from the **ALB Security Group ID**.  
   3. Ensure the application is bound to `0.0.0.0` (not only `127.0.0.1` / `localhost`).  
   4. Check subnet NACLs, Route Tables, and application logs for errors or timeouts.

6. **How do VPC Endpoints save NAT Gateway data-processing costs when EKS nodes pull images from ECR or read from S3?**  
   Routing large S3 reads and ECR container image pulls over a **NAT Gateway** incurs per-GB data-processing charges. Using an **S3 Gateway Endpoint** (free) and **ECR Interface Endpoints** keeps that traffic inside the private AWS network, avoiding NAT Gateway data-processing costs and improving latency.

7. **What is the difference between High Availability and Fault Tolerance in AWS architecture?**  
   - **High Availability (HA)** minimizes downtime using redundancy and automated failover (e.g., RDS Multi-AZ, ASG across AZs), though a brief interruption may occur during failover.  
   - **Fault Tolerance (FT)** aims for **zero downtime** by running redundant active components in parallel so failures are absorbed seamlessly with no interruption.

---

## 8. Cleanup, Cost & Safety Note

- This session is entirely **offline** and architecture-focused—**no AWS resources were created and no cloud charges were incurred**.
- Never commit real AWS Account IDs, access keys, secrets, or production bucket names to public GitHub repositories.

> **Design for failure. Lock down identity. State every trade-off.**
