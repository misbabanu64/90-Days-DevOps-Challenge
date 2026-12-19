# Scenario Drill 1: Private EC2 to Third-Party Database (Allowlisted Static IP)

## Prompt
An application running on EC2 instances in private subnets must connect to an external third-party database that only accepts connections from allowlisted static IP addresses. Design the solution and state your trade-offs.

## Architecture Flow
- **Compute Layer:** Deploy EC2 instances inside **private subnets across two Availability Zones (AZs)** with no public IP addresses.
- **Outbound Routing:** Configure the private subnet Route Tables to route outbound traffic (`0.0.0.0/0` or the specific destination database CIDR) to a **NAT Gateway** located in the **public subnets**.
- **Static Identity:** Attach a static **Elastic IP (EIP)** to each NAT Gateway. Share those EIP(s) with the third-party provider so they can allowlist them.

## Enterprise Alternatives
If the third-party provider supports private connectivity, avoid the public internet entirely by using:
- **AWS PrivateLink** (for supported AWS-hosted services/endpoints)
- **Site-to-Site VPN** (encrypted IPsec tunnel over the internet)
- **AWS Direct Connect** (dedicated private fiber connection for high-bandwidth/low-latency needs)

## Security & Secrets Controls
- **Security Group Egress:** Restrict outbound rules on the EC2 Security Group strictly to the **exact third-party database IP/CIDR and port** (e.g., `5432` for PostgreSQL or `3306` for MySQL).
- **Encryption in Transit:** Enforce **TLS** for all database connections.
- **Secrets Management:** Store database credentials in **AWS Secrets Manager** and let the EC2 instances retrieve them using an **IAM Instance Profile** (no hardcoded passwords).

## Trade-Offs (Cost vs. High Availability)
- **NAT Gateway Cost:** NAT Gateways incur both an **hourly charge** and **data-processing charges per GB**.
- **Single vs. Multi-AZ NAT:**
  - **1 NAT Gateway (single AZ):** Lower cost, but creates a single point of failure (SPOF).
  - **1 NAT Gateway per AZ (2 total):** Eliminates the single point of failure and avoids cross-AZ data transfer charges, **but** doubles the hourly NAT cost and requires the third-party provider to **allowlist two static Elastic IPs**.
