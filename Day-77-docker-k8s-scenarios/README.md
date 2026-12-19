# Day 77 — Interview Mode: Docker & Kubernetes Troubleshooting Scenarios

**Challenge:** DevOps Winter Arc — 90 Days of DevOps Challenge  
**Mode:** Interview Mode (Offline / Local — Zero Cloud Charges)  
**Folder:** `day77-docker-k8s-scenarios/`

---

## Objective
Sharpen container optimization and Kubernetes troubleshooting instincts for technical interviews by:
1. Auditing and refactoring a bloated, insecure Node.js `Dockerfile`.
2. Creating a matching `.dockerignore` file.
3. Writing step-by-step diagnostic playbooks for the top Kubernetes production failures.
4. Reviewing core Docker/Kubernetes internals and answering interview scenario questions.

---

## 1. Core Docker & Kubernetes Revision Checklist (45-Minute Block)

- **Docker Internals:** Image layers & build cache ordering, multi-stage builds, `CMD` vs. `ENTRYPOINT`, bridge vs. host networking, volumes vs. bind mounts, and non-root execution.
- **Kubernetes Control Plane:** `kube-apiserver`, `etcd`, `kube-scheduler`, `kube-controller-manager`, and worker node components (`kubelet`, `kube-proxy`, container runtime).
- **Scheduling & Resources:** CPU/memory `requests` vs. `limits`, QoS classes (`Guaranteed`, `Burstable`, `BestEffort`), `OOMKilled` (Exit Code `137`), taints/tolerations, and node affinity.
- **Health & Traffic:** `livenessProbe` vs. `readinessProbe` vs. `startupProbe`, Services & Endpoints, CoreDNS resolution, and Ingress controllers.

---

## 2. Scenario Drill 1: Refactor a Bloated, Insecure Dockerfile

### Flawed Baseline `Dockerfile`
```dockerfile
FROM node:latest
WORKDIR /app
COPY . .
RUN npm install
EXPOSE 3000
CMD npm start
```

### Problems Identified & Fixed
1. **Unpinned `latest` tag:** Breaks reproducible builds. Fixed by pinning to `node:20.18-alpine`.
2. **`COPY . .` before `npm install`:** Busts the Docker layer cache on every code edit. Fixed by copying `package*.json` first and running `npm ci --omit=dev`.
3. **Runs as `root` by default:** Increases blast radius if compromised. Fixed by using `USER node` with `--chown=node:node`.
4. **Shell form `CMD npm start`:** Runs `/bin/sh -c` as PID 1, which prevents `SIGTERM` from reaching Node.js cleanly during Pod shutdown. Fixed by using exec form `CMD ["node", "server.js"]`.
5. **Missing `.dockerignore`:** Risks copying `node_modules`, `.git`, and `.env` secrets into the image. Fixed by adding a `.dockerignore` file.
6. **Single-stage build:** Keeps unnecessary build artifacts in the final image. Fixed with a multi-stage build.

### Hardened `Dockerfile.fixed`
```dockerfile
# Stage 1: Install production dependencies
FROM node:20.18-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev

# Stage 2: Minimal runtime image
FROM node:20.18-alpine
WORKDIR /app
ENV NODE_ENV=production

# Copy only production dependencies and application code with non-root ownership
COPY --from=builder --chown=node:node /app/node_modules ./node_modules
COPY --chown=node:node . .

# Run as non-root user
USER node

EXPOSE 3000

# Use exec form so PID 1 receives SIGTERM directly for graceful shutdown
CMD ["node", "server.js"]
```

### `.dockerignore`
```text
node_modules
.git
.gitignore
.env
.env.*
*.log
npm-debug.log*
Dockerfile*
README.md
k8s-playbooks.md
.DS_Store
```

---

## 3. Scenario Drill 2: Kubernetes Live Incident Playbooks

### Scenario A — Pod in `CrashLoopBackOff`
1. **Describe the Pod** to inspect Events and Last State exit code:
   ```bash
   kubectl describe pod <pod-name> -n <namespace>
   ```
   - **Exit Code `137`:** `OOMKilled` (container exceeded its memory limit).
   - **Exit Code `1`:** Application error (startup crash, unhandled exception, or invalid config).
2. **Check previous container logs** (before the latest restart):
   ```bash
   kubectl logs <pod-name> -n <namespace> --previous
   ```
3. **Verify configuration and probes:**
   - Check for missing environment variables, `ConfigMap`, or `Secret` keys.
   - Check if an overly aggressive `livenessProbe` (low `initialDelaySeconds` or tight timeout) is killing the container.

### Scenario B — Pod Stuck in `Pending`
1. **Describe the Pod** and read `FailedScheduling` events:
   ```bash
   kubectl describe pod <pod-name> -n <namespace>
   ```
2. **Check scheduling blockers:**
   - **Insufficient resources:** CPU/memory `requests` exceed available node capacity.
   - **Unbound PVC:** Run `kubectl get pvc -n <namespace>`.
   - **Taints/tolerations & node selectors:** Verify the Pod matches node selectors/affinity and tolerates node taints.
   - **Namespace `ResourceQuota`:** Run `kubectl describe resourcequota -n <namespace>`.

### Scenario C — Service Returns `502` / `Connection Refused` via Ingress
1. **Check Service Endpoints:**
   ```bash
   kubectl get endpoints <service-name> -n <namespace>
   ```
   - Empty endpoints list indicates a label selector mismatch or a failing `readinessProbe`.
2. **Verify Service ports (`port` vs. `targetPort`):**
   ```bash
   kubectl describe svc <service-name> -n <namespace>
   ```
3. **Verify Ingress configuration** (`ingressClassName`, host/path rules, backend service/port, and TLS secret):
   ```bash
   kubectl describe ingress <ingress-name> -n <namespace>
   ```

---

## 4. Kubernetes Troubleshooting Quick-Reference Table

| Failure State | First Command | Key Signal to Look For |
| :--- | :--- | :--- |
| `CrashLoopBackOff` | `kubectl logs <pod> --previous` | Application stack trace or Exit Code `137` (`OOMKilled`) in `describe` |
| `ImagePullBackOff` | `kubectl describe pod <pod>` | Wrong image tag, missing `imagePullSecrets`, or node ECR/NAT access issue |
| `Pending` | `kubectl describe pod <pod>` | `FailedScheduling`: insufficient resources, unbound PVC, or taint mismatch |
| Service Unreachable | `kubectl get endpoints <svc>` | Empty endpoints list (selector mismatch or failing readiness probe) |
| Node `NotReady` | `kubectl describe node <node>` | `MemoryPressure`, `DiskPressure`, kubelet stopped, or CNI failure |

---

## 5. Submission Checklist Answers

### Why exec form (`CMD ["node", "server.js"]`) matters for graceful Pod termination
When Kubernetes deletes a Pod, it sends `SIGTERM` to PID 1 and waits for `terminationGracePeriodSeconds` before sending `SIGKILL`.
- **Shell form (`CMD npm start`)** starts `/bin/sh -c` as PID 1 and spawns Node.js as a child process. The shell typically does not forward `SIGTERM` cleanly, so the app is eventually force-killed with `SIGKILL`.
- **Exec form (`CMD ["node", "server.js"]`)** runs Node.js directly as PID 1, allowing it to receive `SIGTERM`, close connections cleanly, and shut down gracefully.

### Difference between `livenessProbe` failure and `readinessProbe` failure
- **`livenessProbe` failure:** Kubernetes assumes the container is unhealthy or deadlocked and **restarts the container** (repeated failures lead to `CrashLoopBackOff`).
- **`readinessProbe` failure:** Kubernetes does **not** restart the container. It removes the Pod's IP from the Service `Endpoints` so no new traffic is routed to it until it becomes ready again.

---

## 6. Interview Questions & Concise Answers

1. **A Pod is in `CrashLoopBackOff` with Exit Code `137`. What happened, and how do you diagnose and fix it?**  
   Exit Code `137` usually means `OOMKilled` (the container exceeded its memory limit). Confirm with `kubectl describe pod <pod>`, check memory usage/leaks, and either optimize the app or increase the memory `limit` (and adjust `request`).
2. **Difference between `livenessProbe`, `readinessProbe`, and `startupProbe`?**  
   - `startupProbe`: Checks if the app has finished starting (disables liveness/readiness until it passes).
   - `readinessProbe`: Controls whether the Pod receives Service traffic.
   - `livenessProbe`: Controls whether Kubernetes restarts a dead/stuck container.
3. **A Deployment has 3 running Pods, but curling the Service returns connection refused. How do you debug?**  
   Check `kubectl get endpoints <svc>` (empty = selector mismatch or failing readiness probe), verify `port` vs. `targetPort` in `kubectl describe svc <svc>`, and confirm the app is listening on `0.0.0.0:<targetPort>` inside the container.
4. **How do CPU limits differ from Memory limits in Kubernetes?**  
   Exceeding **CPU limits** causes **throttling** (the container slows down but stays alive). Exceeding **Memory limits** causes **OOMKill** (Exit Code `137`, container is terminated).
5. **How does Docker layer caching work, and how do multi-stage builds help?**  
   Each instruction creates a cached layer; if a layer changes, all subsequent layers rebuild. Copying `package*.json` before source code maximizes cache hits. Multi-stage builds keep only the runtime artifacts in the final image, reducing image size and attack surface.
6. **What happens when you run `kubectl apply -f deployment.yaml` until the Pod is running?**  
   `kubectl` sends the manifest to `kube-apiserver` → validated and persisted in `etcd` → `kube-controller-manager` creates a `ReplicaSet` and Pod objects → `kube-scheduler` assigns Pods to worker nodes → `kubelet` instructs the container runtime to pull the image and start the container, while `kube-proxy` updates networking rules.
7. **A Pod cannot resolve internal service names like `api-svc.default.svc.cluster.local`. How do you debug DNS?**  
   Check CoreDNS Pods (`kubectl get pods -n kube-system -l k8s-app=kube-dns`), inspect `/etc/resolv.conf` inside the Pod, test resolution with `nslookup` or `dig`, and check CoreDNS logs and any restrictive `NetworkPolicy` blocking UDP/TCP port `53`.

---

## 7. Cleanup, Cost & Safety Note
This interview-prep session runs locally/offline with **zero AWS resources and zero cloud charges**. If you test the refactored `Dockerfile.fixed` locally, remove temporary images afterward with `docker rmi <image-name>`.

> **Golden Rule:** Inspect events first. Read previous logs. Isolate the layer.
