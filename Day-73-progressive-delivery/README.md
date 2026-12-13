# Day 73 — Progressive Delivery: Blue/Green & Canary Deployments

## Overview
This lab demonstrates zero-downtime deployment strategies on a local Kubernetes cluster (`kind`) without incurring any cloud costs. It covers:
- **Blue/Green Deployments:** Running two identical environments (`app-blue` and `app-green`) side by side and switching 100% of live traffic atomically by updating a Kubernetes `Service` selector.
- **Instant Rollbacks:** Reverting traffic back to the stable version (`v1.0`) within seconds when issues are detected.
- **Canary Traffic Splitting:** Distributing live traffic across multiple versions (`~75% Blue / ~25% Green`) using replica-weighted Kubernetes Service selection to limit blast radius.
- **Production Progressive Delivery Concepts:** Understanding how **Argo Rollouts**, Ingress controllers/Service Meshes, Prometheus SLI gates, and backward-compatible database migrations enable safe automated releases.

---

## Project Structure
```text
day73-progressive-delivery/
├── blue-green.yaml
├── README.md
└── screenshots/
    ├── 01-blue-traffic.png
    ├── 02-green-cutover.png
    └── 03-canary-split.png
```

---

## Prerequisites
- Local Kubernetes cluster (`kind` or `minikube`)
- `kubectl` CLI installed and configured
- Docker service running locally

---

## Step-by-Step Lab Execution

### 1. Create Working Directory & Manifest (`blue-green.yaml`)
Create the `delivery-lab` namespace, two Deployments (`app-blue` with 3 replicas and `app-green` with 1 replica), and a ClusterIP Service (`web-svc`) initially routing 100% of traffic to `version: blue`.

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: delivery-lab
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-blue
  namespace: delivery-lab
spec:
  replicas: 3
  selector:
    matchLabels:
      app: demo
      version: blue
  template:
    metadata:
      labels:
        app: demo
        version: blue
    spec:
      containers:
      - name: echo
        image: hashicorp/http-echo:1.0
        args: ["-text=Version BLUE (v1.0)"]
        ports:
        - containerPort: 5678
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-green
  namespace: delivery-lab
spec:
  replicas: 1
  selector:
    matchLabels:
      app: demo
      version: green
  template:
    metadata:
      labels:
        app: demo
        version: green
    spec:
      containers:
      - name: echo
        image: hashicorp/http-echo:1.0
        args: ["-text=Version GREEN (v2.0)"]
        ports:
        - containerPort: 5678
---
apiVersion: v1
kind: Service
metadata:
  name: web-svc
  namespace: delivery-lab
spec:
  selector:
    app: demo
    version: blue
  ports:
  - port: 80
    targetPort: 5678
```

### 2. Deploy Resources & Wait for Pods
Apply the manifest and verify that all 4 Pods (`3 Blue + 1 Green`) reach the `Ready` state:

```bash
kubectl apply -f blue-green.yaml
kubectl wait --for=condition=ready pod -l app=demo -n delivery-lab --timeout=60s
```

### 3. Verify 100% Traffic Hits Version BLUE (v1.0)
Run an ephemeral `curl` Pod inside `delivery-lab` to verify that all incoming requests are routed to `Version BLUE (v1.0)` before cutover:

```bash
kubectl run tester -n delivery-lab --rm -i --restart=Never --image=curlimages/curl:8.10.1 -- \
  sh -c 'for i in 1 2 3 4; do curl -s http://web-svc; done'
```

**Observed Output:**
```text
Version BLUE (v1.0)
Version BLUE (v1.0)
Version BLUE (v1.0)
Version BLUE (v1.0)
pod "tester" deleted
```

![100% Traffic on Blue](screenshots/01-blue-traffic.png)

### 4. Execute Blue/Green Cutover to Version GREEN (v2.0)
Patch the `web-svc` selector atomically so 100% of traffic switches immediately to `version: green`, then test with `curl`:

```bash
kubectl patch service web-svc -n delivery-lab -p '{"spec": {"selector": {"app": "demo", "version": "green"}}}'

kubectl run tester -n delivery-lab --rm -i --restart=Never --image=curlimages/curl:8.10.1 -- \
  sh -c 'for i in 1 2 3 4; do curl -s http://web-svc; done'
```

**Observed Output:**
```text
Version GREEN (v2.0)
Version GREEN (v2.0)
Version GREEN (v2.0)
Version GREEN (v2.0)
pod "tester" deleted
```

![100% Traffic on Green After Cutover](screenshots/02-green-cutover.png)

### 5. Execute Instant Rollback to Version BLUE (v1.0)
Revert the Service selector back to `version: blue` to perform an instantaneous rollback without waiting for Pod recreation:

```bash
kubectl patch service web-svc -n delivery-lab -p '{"spec": {"selector": {"app": "demo", "version": "blue"}}}'
```

### 6. Execute Canary Traffic Split (~75% Blue / ~25% Green)
Remove the `version` key from the `web-svc` selector so Kubernetes load-balances requests across all Pods matching `app=demo` (`3 Blue Pods` + `1 Green Pod`), then run an 8-request loop:

```bash
kubectl patch service web-svc -n delivery-lab --type=json \
  -p '[{"op":"remove", "path":"/spec/selector/version"}]'

kubectl run tester -n delivery-lab --rm -i --restart=Never --image=curlimages/curl:8.10.1 -- \
  sh -c 'for i in $(seq 1 8); do curl -s http://web-svc; done'
```

**Observed Output (Sample):**
```text
Version BLUE (v1.0)
Version BLUE (v1.0)
Version GREEN (v2.0)
Version BLUE (v1.0)
Version BLUE (v1.0)
Version GREEN (v2.0)
Version BLUE (v1.0)
Version BLUE (v1.0)
pod "tester" deleted
```

![Canary Split Mixed Output](screenshots/03-canary-split.png)

---

## Deployment Strategies Comparison

| Strategy | Traffic Shift | Blast Radius | Rollback Speed | Compute Cost & Trade-Off |
| :--- | :--- | :--- | :--- | :--- |
| **Rolling Update** | Gradual Pod replacement (`maxSurge`, `maxUnavailable`) | **Medium–High:** Gradually exposes an increasing percentage of users without isolated traffic gating. | **Moderate:** Must terminate new Pods and recreate old Pods sequentially. | **Lowest resource overhead:** Reuses existing cluster capacity, but lacks fine-grained traffic percentage control. |
| **Blue/Green** | Atomic `0% → 100%` cutover via Service/Ingress selector | **High at cutover, Zero during pre-testing:** Full environment can be validated before switching live traffic. | **Instant:** Flip the Service or Ingress selector back to the Blue deployment in seconds. | **Highest compute cost (~2x):** Requires running two complete production environments simultaneously during the release window. |
| **Canary** | Weighted progression (e.g., `5% → 10% → 50% → 100%`) | **Lowest:** Limits failure impact to a small percentage of live users before full promotion. | **Fast:** Drain Canary weight back to `0%` immediately. | **Low–Moderate overhead:** Native Services only split coarsely by replica ratio; requires an Ingress controller, Service Mesh, or Argo Rollouts for exact weights. |

---

## Key Architecture & Production Concepts

### 1. Why Destructive Database Schema Changes Break Blue/Green & Canary Rollbacks
During a Canary release, `v1.0` and `v2.0` run simultaneously against the same database. During a Blue/Green release, `v1.0` must remain ready to take over immediately if a rollback is triggered. If `v2.0` executes a destructive schema migration—such as **dropping a column**, **renaming a column**, or **changing a column's data type**—any `v1.0` application instance still querying the old schema will fail with database errors upon rollback or concurrent traffic routing.

**Solution — The Expand-and-Contract Pattern:**
1. **Expand:** Add new columns/tables alongside existing ones while keeping old columns intact and backward-compatible.
2. **Dual-Write / Migrate:** Update the application to write to both old and new columns and backfill historical data.
3. **Switch & Verify:** Roll out `v2.0` completely and confirm zero rollbacks are needed.
4. **Contract:** Drop legacy columns only after `v1.0` has been fully decommissioned.

### 2. Automated Progressive Delivery with Argo Rollouts
In production Kubernetes environments, native `Deployment` objects are replaced with the **Argo Rollouts** `Rollout` CRD paired with an Ingress controller (NGINX, AWS ALB) or Service Mesh (Istio, Linkerd):
- **Traffic Weights:** Route exact traffic percentages (e.g., `5%` → `20%` → `50%` → `100%`) independent of Pod replica counts.
- **Metric-Gated Promotions (`AnalysisTemplate`):** Automatically query **Prometheus** SLIs (such as HTTP `5xx` error rates and `p95` latency) at each step.
- **Automated Rollbacks:** Immediately abort the rollout and shift `100%` of traffic back to the stable ReplicaSet if error or latency thresholds are breached.

---

## Cleanup & Resource Safety
Remove all lab resources after completion to keep the local environment clean:

```bash
kubectl delete namespace delivery-lab
kind delete cluster --name delivery-cluster
```

---

## Submission Checklist
- [x] `blue-green.yaml` created and applied cleanly
- [x] Terminal screenshot showing 100% of requests hitting `Version BLUE (v1.0)` before cutover
- [x] Terminal screenshot showing 100% of requests hitting `Version GREEN (v2.0)` immediately after cutover
- [x] Terminal screenshot of the 8-request loop during Canary split showing mixed Blue and Green responses
- [x] Comparison of Rolling Update, Blue/Green, and Canary strategies documented
- [x] Explanation of destructive database schema changes and the expand-and-contract pattern included
- [x] Lab namespace and temporary cluster cleaned up
