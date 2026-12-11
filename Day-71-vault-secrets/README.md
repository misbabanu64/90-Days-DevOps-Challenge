# Day 71: Secrets Management with HashiCorp Vault

## Overview
In this lab, we deployed a local **HashiCorp Vault** server in development mode using Docker Compose, practiced storing and versioning application secrets using the **KV v2** secrets engine, wrote a least-privilege **HCL policy**, and verified scoped token access and denial.

---

## 1. Architecture & Core Concepts
* **Why Plain Kubernetes Secrets Are Insufficient:** Default Kubernetes `Secret` objects are merely **base64-encoded** (not encrypted) in `etcd` and can be easily decoded by anyone with API read access or if accidentally committed to Git.
* **Vault Architecture:**
  * **Storage Backend:** Stores encrypted data (in-memory in `dev` mode; Raft/Consul/cloud storage in production).
  * **Encryption Barrier:** All data passing between Vault and the storage backend is encrypted/decrypted here.
  * **Seal/Unseal Mechanism:** Vault starts in a *sealed* state where it knows how to access storage but cannot decrypt it until unsealed using unseal keys (Shamir's Secret Sharing) or Cloud KMS auto-unseal.
  * **Audit Logs:** Records every request and response made to Vault for compliance and forensics.
* **Secrets Engines:**
  * **KV v2 (Key-Value Version 2):** Stores static secrets with version history, soft-delete, and metadata tracking.
  * **Dynamic Secrets:** Generates short-lived credentials (e.g., database users, AWS IAM credentials) on demand with a strict Time-To-Live (TTL) and automatic revocation.

---

## 2. Project Structure
```text
day71-vault-secrets/
├── docker-compose.yml
├── app-read-policy.hcl
├── screenshots/
│   ├── 01-kv-metadata.png
│   ├── 02-read-allowed.png
│   └── 03-admin-denied.png
└── README.md
```

---

## 3. Configuration Files

### `docker-compose.yml`
```yaml
services:
  vault:
    image: hashicorp/vault:1.17
    container_name: day71-vault
    ports:
      - "8200:8200"
    environment:
      - VAULT_DEV_ROOT_TOKEN_ID=root-dev-token
      - VAULT_DEV_LISTEN_ADDRESS=0.0.0.0:8200
    cap_add:
      - IPC_LOCK
```

### `app-read-policy.hcl`
```hcl
# Allow read-only access ONLY to the orders-app secret in KV v2
path "secret/data/orders-app" {
  capabilities = ["read"]
}

# Explicitly deny access to admin secrets
path "secret/data/admin/*" {
  capabilities = ["deny"]
}
```

---

## 4. Execution Steps & Lab Verification

### Step 1: Start Vault Server & Check Status
```bash
docker compose up -d
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 day71-vault vault status
```

### Step 2: Store Versioned Secrets (KV v2) & Restricted Admin Secret
```bash
# Store Version 1 of orders-app secret
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root-dev-token day71-vault \
  vault kv put secret/orders-app db_user=orders_svc db_pass=temp-v1-pass

# Store Version 2 of orders-app secret
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root-dev-token day71-vault \
  vault kv put secret/orders-app db_user=orders_svc db_pass=temp-v2-pass

# Store restricted admin secret
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root-dev-token day71-vault \
  vault kv put secret/admin/billing api_key=restricted-demo-key

# Inspect version metadata (confirming v1 and v2 exist)
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root-dev-token day71-vault \
  vault kv metadata get secret/orders-app
```

**Screenshot 1: KV v2 Metadata Showing Versions 1 & 2**
![KV Metadata](./screenshots/01-kv-metadata.png)

### Step 3: Load HCL Policy & Mint a Short-Lived Scoped Token
```bash
# Copy HCL policy into container and write policy to Vault
docker cp app-read-policy.hcl day71-vault:/tmp/app-read-policy.hcl
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root-dev-token day71-vault \
  vault policy write app-read /tmp/app-read-policy.hcl

# Mint a 15-minute scoped token attached only to app-read
SCOPED_TOKEN=$(docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root-dev-token day71-vault \
  vault token create -policy=app-read -ttl=15m -field=token)
```

### Step 4: Test Least-Privilege Access Enforcement
```bash
# Allowed path: Reading secret/orders-app succeeds
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=$SCOPED_TOKEN day71-vault \
  vault kv get secret/orders-app

# Denied path: Reading secret/admin/billing returns 403 permission denied
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=$SCOPED_TOKEN day71-vault \
  vault kv get secret/admin/billing
```

**Screenshot 2: Scoped Token Reading `secret/orders-app` (Allowed)**
![Allowed Read](./screenshots/02-read-allowed.png)

**Screenshot 3: Scoped Token Blocked from `secret/admin/billing` (`403 permission denied`)**
![Admin Denied](./screenshots/03-admin-denied.png)

### Step 5: Cleanup
```bash
docker compose down -v
```

---

## 5. Submission Checklist Answers

### Q1. Difference between Static Secrets (KV v2) and Dynamic Secrets with Leases/TTLs
| Feature | Static Secrets (KV v2) | Dynamic Secrets |
| :--- | :--- | :--- |
| **Creation** | Pre-created by operators/admins and stored in Vault. | Generated on demand per application/Pod request. |
| **Lifespan** | Long-lived; persists until manually updated or deleted. | Short-lived with a strict **Lease / TTL** (Time-To-Live). |
| **Rotation** | Requires manual or scheduled external rotation workflows. | Automatically rotated and revoked by Vault when the lease expires. |
| **Blast Radius** | If leaked, remains valid until revoked/rotated manually. | Minimal blast radius; credentials expire automatically and are unique per consumer. |

### Q2. How Kubernetes Pods Authenticate to Vault Without Hardcoded Tokens
Kubernetes Pods use the **Vault Kubernetes Auth Method** so no static Vault tokens are ever baked into container images or manifests:
1. Each Pod is assigned a Kubernetes **ServiceAccount**, which automatically mounts a short-lived **ServiceAccount JWT token** inside the Pod.
2. When the Pod starts, the **Vault Agent Sidecar** (or **External Secrets Operator**) sends this JWT along with a Vault role name to Vault's `/v1/auth/kubernetes/login` endpoint.
3. Vault validates the JWT against the Kubernetes API server's `TokenReview` API.
4. Once verified, Vault maps the Pod's ServiceAccount and Namespace to a bound HCL policy and returns a short-lived, scoped Vault token to retrieve the required secrets.

---

## 6. Key Interview Q&A Reference

1. **Why are default Kubernetes `Secret` objects not considered secure on their own?**
   * They are stored in `etcd` as base64-encoded plaintext by default (not encrypted at rest unless `EncryptionConfiguration` is enabled), lack built-in dynamic rotation, and are easily exposed if committed to Git or accessed via broad RBAC permissions.
2. **Difference between Vault `dev` mode and a Production Vault cluster?**
   * `dev` mode runs in memory (data lost on restart), starts automatically unsealed with a hardcoded root token, and disables TLS. Production Vault uses persistent HA storage (like Integrated Raft), requires explicit unsealing (or KMS auto-unseal), enforces TLS everywhere, and disables the initial root token after setup.
3. **What is the Vault seal/unseal process, and how does auto-unseal with AWS KMS work?**
   * Vault encrypts its storage using a **root key** (master key), which itself is encrypted by an **unseal key**. On startup, Vault is sealed because it cannot decrypt the root key. With **AWS KMS auto-unseal**, Vault delegates protection of the root key to an AWS KMS CMK; on startup, Vault authenticates via IAM and asks KMS to decrypt the root key automatically without human intervention.
4. **Why should the Vault root token never be used by applications or CI/CD pipelines?**
   * The root token bypasses all HCL policy restrictions and has unrestricted privileges across every path in Vault. Applications and CI/CD jobs should use dedicated auth methods (AppRole, OIDC, Kubernetes Auth) with least-privilege policies and short TTLs.
5. **Vault Agent Sidecar Injector vs. External Secrets Operator (ESO):**
   * **Vault Agent Sidecar Injector** mutates Pods to run a Vault Agent container alongside the app, rendering secrets directly into a shared in-memory volume (`tmpfs`) without creating native Kubernetes `Secret` objects.
   * **External Secrets Operator (ESO)** runs as a cluster-wide controller that fetches secrets from Vault and syncs them into native Kubernetes `Secret` objects so standard workloads can consume them as environment variables or volume mounts.
