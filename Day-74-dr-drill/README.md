# DevOps Winter Arc — Day 74: Disaster Recovery, RTO/RPO & Backup/Restore Drills

## Objective
Define Recovery Time Objective (RTO) and Recovery Point Objective (RPO), execute a timed logical backup-and-restore disaster recovery (DR) drill on a local PostgreSQL container using Docker Compose, verify data integrity after a simulated total volume loss, and evaluate cloud and Kubernetes DR architectures.

---

## Repository Structure
```text
Day-74-dr-drill/
├── docker-compose.yml
├── README.md
└── screenshots/
    ├── 01-backup-file-size.png
    ├── 02-disaster-and-timed-restore.png
    └── 03-rpo-observation.png
```

---

## 1. Core Disaster Recovery Concepts
* **RTO (Recovery Time Objective):** The maximum acceptable downtime from the onset of a disaster until the service is fully restored and operational.
* **RPO (Recovery Point Objective):** The maximum acceptable amount of data loss measured in time, which directly dictates backup or replication frequency.
* **High Availability (HA) vs. Disaster Recovery (DR):**
  * **HA** focuses on surviving localized component, node, or Availability Zone (AZ) failures automatically with minimal or zero interruption (e.g., load balancers, multi-AZ clusters).
  * **DR** focuses on surviving catastrophic events such as full region outages, data corruption, ransomware, or accidental deletion (`DROP TABLE`), requiring cross-region backups and documented recovery procedures.
* **The 3-2-1 Backup Rule:**
  * Maintain **3** total copies of data (1 primary + 2 backups).
  * Store them on **2** different storage media or tiers (e.g., local NVMe/EBS + object storage).
  * Keep **1** copy offsite and immutable (e.g., cross-region AWS S3 bucket with **S3 Object Lock** enabled) to protect against regional disasters and ransomware.

---

## 2. Disaster Recovery Runbook (Local PostgreSQL Drill)

### Drill Targets
* **Target RTO:** `3 minutes` (180 seconds)
* **Target RPO:** Last verified logical snapshot (`pg_dump`) prior to failure

### Step 1: Provision Database & Seed Production Records
```bash
docker compose up -d
sleep 3
docker exec -i day74-postgres psql -U appuser -d ordersdb <<'EOF'
CREATE TABLE orders (id SERIAL PRIMARY KEY, item TEXT NOT NULL, amount INT NOT NULL);
INSERT INTO orders (item, amount) VALUES ('Cloud Server', 120), ('Managed DB', 250), ('Load Balancer', 45);
SELECT * FROM orders;
EOF
```

### Step 2: Create & Verify Logical Backup (`pg_dump`)
```bash
docker exec day74-postgres pg_dump -U appuser -d ordersdb > backups/ordersdb_backup.sql
ls -lh backups/ordersdb_backup.sql
```
* **Verified Output:** `backups/ordersdb_backup.sql` created with size **`2.0K`**.

![Backup File Size](screenshots/01-backup-file-size.png)

### Step 3: Simulate Total Disaster & Execute Timed Restore
Destroy both the running container and its persistent Docker volume (`pgdata`), then time the full rebuild and SQL restoration:
```bash
# Simulate total container + volume loss
docker compose down -v

# Start recovery timer and restore database
START_TIME=$(date +%s)
docker compose up -d
until docker exec day74-postgres pg_isready -U appuser -d ordersdb >/dev/null 2>&1; do sleep 1; done
docker exec -i day74-postgres psql -U appuser -d ordersdb < backups/ordersdb_backup.sql
END_TIME=$(date +%s)
echo "Measured Recovery Time (Actual RTO): $((END_TIME - START_TIME)) seconds"

# Verify data integrity
docker exec day74-postgres psql -U appuser -d ordersdb -c "SELECT * FROM orders;"
```

![Disaster and Timed Restore](screenshots/02-disaster-and-timed-restore.png)

### Step 4: RPO Observation (Post-Backup Data Loss Test)
Insert a 4th record after the backup was taken, repeat the total volume destruction and restore from the prior snapshot, and verify the state of the table:
```bash
docker exec day74-postgres psql -U appuser -d ordersdb -c "INSERT INTO orders (item, amount) VALUES ('Kubernetes Cluster', 500); SELECT * FROM orders;"
docker compose down -v
docker compose up -d
until docker exec day74-postgres pg_isready -U appuser -d ordersdb >/dev/null 2>&1; do sleep 1; done
docker exec -i day74-postgres psql -U appuser -d ordersdb < backups/ordersdb_backup.sql
docker exec day74-postgres psql -U appuser -d ordersdb -c "SELECT * FROM orders;"
```

![RPO Observation](screenshots/03-rpo-observation.png)

### Step 5: Environment Cleanup
```bash
docker compose down -v
rm -f backups/ordersdb_backup.sql
```

---

## 3. Drill Analysis & Submission Checklist Findings

### RTO Comparison (Measured vs. Target)
* **Target RTO:** `180 seconds` (3 minutes)
* **Measured Recovery Time (Actual RTO):** `~5–6 seconds`
* **Conclusion:** The actual recovery time was well within the 3-minute target RTO (~97% faster than threshold). However, in production environments with multi-gigabyte or terabyte datasets, network transfer speeds, EBS volume provisioning, and index rebuilding significantly increase restore duration—making automated, periodic timed drills mandatory.

### RPO Observation & Impact of the 4th Row
* After inserting the 4th row (`Kubernetes Cluster`, `$500`) **post-backup** and simulating a disaster (`docker compose down -v`), restoring from `ordersdb_backup.sql` recovered only the original 3 rows (`Cloud Server`, `Managed DB`, `Load Balancer`).
* **The 4th row was permanently lost.** This directly demonstrates how **RPO is bounded by backup frequency**: any transaction committed between the last completed backup and the moment of failure falls outside the recovery point and cannot be recovered from that snapshot alone.

---

## 4. Cloud DR Strategies Comparison

| DR Strategy | Typical RTO / RPO | Architecture Pattern | Relative Cost |
| :--- | :--- | :--- | :--- |
| **Backup & Restore** | Hours / Hours | Store encrypted snapshots/backups in a secondary region; provision compute and database infrastructure on demand during a disaster. | Lowest (`$`) |
| **Pilot Light** | Tens of minutes / Minutes | Core data layer (e.g., RDS read replica) runs continuously in the DR region; compute/app servers remain off or minimal and scale up only on failover. | Low–Moderate (`$$`) |
| **Warm Standby** | Minutes / Seconds–Minutes | A scaled-down but fully functional live copy of the entire production stack runs in the DR region; auto-scales to full capacity upon failover. | Moderate–High (`$$$`) |
| **Multi-Site Active-Active** | Near-zero / Near-zero | Full production capacity runs simultaneously across multiple regions serving live user traffic via DNS/global load balancing. | Highest (`$$$$`) |

### Pilot Light vs. Warm Standby
* **Cost:** **Pilot Light** is significantly cheaper because only critical data replication runs continuously while compute resources remain turned off until failover. **Warm Standby** incurs higher ongoing baseline costs because application servers, load balancers, and supporting services run 24/7 at reduced capacity.
* **Complexity:** **Pilot Light** requires orchestration scripts or IaC automation to spin up compute tiers and wire dependencies during an emergency. **Warm Standby** has simpler failover activation (traffic shifting + horizontal scaling) but requires continuous configuration parity between primary and DR stacks.
* **RTO:** **Warm Standby** achieves a much lower RTO (a few minutes) since services are already warm and passing health checks, whereas **Pilot Light** takes tens of minutes to provision and boot compute instances before serving traffic.

---

## 5. Kubernetes Disaster Recovery (Terraform + ArgoCD + Velero)
In production Amazon EKS or Kubernetes environments, full cluster recovery requires combining Infrastructure-as-Code, GitOps, and stateful backup tooling:
1. **Terraform (Infrastructure Layer):** Rebuilds the underlying cloud infrastructure from scratch—VPC networking, IAM roles, security groups, EKS control plane, managed node groups, and external managed databases (e.g., RDS).
2. **ArgoCD (Stateless Workload & Config Layer):** Automatically reconciles the newly created cluster against the Git repository, redeploying all Kubernetes manifests, Helm charts, Ingress controllers, and stateless microservices declaratively.
3. **Velero (Stateful Data & PersistentVolume Layer):** Restores cluster-level resources and `PersistentVolumeClaims` (PVCs) from object storage snapshots (such as S3) that GitOps cannot track, bringing back stateful workloads and application data intact.

---

## 6. Key DevOps / SRE Interview Takeaways
* **Why an untested backup is only a hope:** Corrupted dumps, missing IAM permissions, expired encryption keys, schema mismatches, or underestimated restore durations often remain hidden until a real outage occurs. Only verified, timed restores guarantee recoverability.
* **Point-in-Time Recovery (PITR) for Accidental `DROP TABLE`:** If a developer drops a table at `2:15 PM`, relying on a nightly snapshot would lose hours of data. With **PITR** (using PostgreSQL Write-Ahead Logs / WAL archiving or AWS RDS automated backups), the database can be restored to `2:14:59 PM`—reducing RPO to seconds.
