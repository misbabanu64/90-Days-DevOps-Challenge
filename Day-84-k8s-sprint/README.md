# Day 84: Kubernetes Interview Sprint — Revision & Troubleshooting Playbooks

**Challenge:** 90 Days of DevOps Challenge (DevOps Winter Arc)  
**Folder:** `Day-84-k8s-sprint`  
**Environment:** Local Kubernetes cluster using `kind` (`sprint-lab`) on WSL2 Ubuntu (zero cloud/AWS EKS cost)

---

## Objective

Master Kubernetes technical interviews by combining:
1. Structured revision of core cluster internals and architecture.
2. Hands-on live break-and-fix troubleshooting drills on a local `kind` cluster.
3. Timed spoken responses across the 6 most common production incidents and 10 high-yield interview questions.

---

## Repository Structure

```text
Day-84-k8s-sprint/
├── broken-stack.yaml
├── web-api-svc-fixed.yaml
├── notes.md
├── README.md
└── Screenshots/
    ├── 01-crash-demo-logs.png
    ├── 02-endpoints-before.png
    └── 03-endpoints-after.png
```

---

## 1. Core Kubernetes Revision Topics

* **Control Plane & Request Flow:** `kube-apiserver`, `etcd`, `kube-scheduler`, `kube-controller-manager`, and worker node components (`kubelet`, `kube-proxy`, `containerd`).
* **Workloads & Scheduling:** Pods, ReplicaSets, Deployments, StatefulSets (stable network ID + PVC per Pod), DaemonSets, Jobs/CronJobs, taints/tolerations, and node/pod affinity.
* **Resources & Autoscaling:** CPU/memory requests vs. limits, QoS classes (`Guaranteed`, `Burstable`, `BestEffort`), HPA (Pod scaling), and Cluster Autoscaler / Karpenter (Node scaling).
* **Networking & Service Discovery:** `ClusterIP`, `NodePort`, `LoadBalancer`, Headless Services, Endpoints, CoreDNS, Ingress (L7 routing + TLS), and NetworkPolicies.
* **Storage & Security:** Volumes, PV/PVC, StorageClasses, Dynamic Provisioning, RBAC (`Role` / `ClusterRole`), ServiceAccounts, IRSA, and Pod `securityContext`.

---

## 2. Practical Lab: Live Break-and-Fix Drill

### Bugs Introduced in `broken-stack.yaml`
1. **CrashLoopBackOff Pod (`crash-demo`):** Container executes a command that prints an error and exits with status code `1`.
2. **Service with Zero Endpoints (`web-api-svc`):** Service selector uses `app: web-api-wrong-label` instead of matching the Pod label `app: web-api`.

### Step-by-Step Execution

#### A. Start Docker & Create Local `kind` Cluster
```bash
sudo service docker start
sudo service docker status
kind create cluster --name sprint-lab
kubectl config current-context
```

#### B. Deploy the Broken Stack
```bash
kubectl apply -f broken-stack.yaml
```
Resources created:
* `namespace/sprint-debug`
* `deployment.apps/web-api`
* `service/web-api-svc`
* `pod/crash-demo`

#### C. Diagnose the `CrashLoopBackOff` Pod
```bash
kubectl get pods -n sprint-debug
kubectl describe pod crash-demo -n sprint-debug
kubectl logs crash-demo -n sprint-debug --previous
```
**Root Cause:** The container `bad-cmd` inside `crash-demo` repeatedly prints:
```text
Starting app...
Fatal error!
```
and exits with a non-zero status, putting the Pod into `CrashLoopBackOff`.

![CrashLoopBackOff Pod Logs](Screenshots/01-crash-demo-logs.png)

#### D. Diagnose & Fix the Unreachable Service (Empty Endpoints)
Check endpoints before the fix:
```bash
kubectl get endpoints web-api-svc -n sprint-debug
kubectl get pods -n sprint-debug --show-labels
```
**Root Cause:** Endpoints are empty (`<none>`) because the Service selector (`app: web-api-wrong-label`) does not match the Deployment Pod labels (`app: web-api`).

![Endpoints Before Patch](Screenshots/02-endpoints-before.png)

Patch the Service selector to match the Pod labels:
```bash
kubectl patch svc web-api-svc -n sprint-debug -p '{"spec": {"selector": {"app": "web-api"}}}'
```

Verify endpoints are populated immediately after the patch:
```bash
kubectl get endpoints web-api-svc -n sprint-debug
```

![Endpoints After Patch](Screenshots/03-endpoints-after.png)

The corrected Service definition is also saved in [`web-api-svc-fixed.yaml`](web-api-svc-fixed.yaml).

---

## 3. The 6 Essential Kubernetes Incident Playbooks

| Incident | First Commands | Key Root Causes & Fix |
| :--- | :--- | :--- |
| **CrashLoopBackOff** | `kubectl describe pod`<br>`kubectl logs --previous` | App exception (Exit 1), `OOMKilled` (Exit 137 → raise memory limit), missing env/ConfigMap, or overly strict `livenessProbe`. |
| **Pod Pending** | `kubectl describe pod` | `FailedScheduling`: requests exceed node capacity, taint/toleration mismatch, unbound PVC, or namespace quota exhausted. |
| **ImagePullBackOff** | `kubectl describe pod` | Typo in image tag, missing `imagePullSecrets`, node IAM role lacks ECR pull policy, or NAT/VPC endpoint outage. |
| **Service Not Working** | `kubectl get endpoints`<br>`kubectl describe svc` | Empty endpoints (label selector mismatch or failing `readinessProbe`), `port` vs. `targetPort` mix-up, or NetworkPolicy block. |
| **DNS Failure** | `kubectl get pods -n kube-system`<br>`nslookup kubernetes.default` | CoreDNS Pods unhealthy, `/etc/resolv.conf` misconfigured, or an Egress NetworkPolicy blocking UDP/TCP port 53. |
| **Node NotReady** | `kubectl describe node`<br>`journalctl -u kubelet` | `DiskPressure` / `MemoryPressure`, stopped `kubelet`, CNI plugin crash, or cloud instance failure (cordon, drain, replace). |

---

## 4. High-Yield Interview Questions

Short written answers for all 10 sprint questions are documented in [`notes.md`](notes.md), covering:
1. Full request flow of `kubectl apply -f deploy.yaml`
2. Deployment vs. StatefulSet vs. DaemonSet
3. `CrashLoopBackOff` Exit Code 137 & CPU vs. Memory limits
4. `livenessProbe`, `readinessProbe`, and `startupProbe`
5. Debugging Ingress `502 Bad Gateway` with 3 healthy Pods
6. Kubernetes DNS resolution and troubleshooting
7. PV, PVC, and StorageClass dynamic provisioning
8. Graceful Pod termination lifecycle
9. `PodDisruptionBudget` (PDB) and `topologySpreadConstraints`
10. HPA vs. Cluster Autoscaler / Karpenter

---

## 5. Cleanup & Cost Safety

After completing the lab and capturing evidence, all local resources were removed to keep system load low:

```bash
kubectl delete namespace sprint-debug
kind delete cluster --name sprint-lab
sudo service docker stop
```

* **Cloud Cost:** `$0.00` (100% local `kind` cluster; zero AWS EKS resources provisioned).

---

## Key Takeaways

* Always check events first (`kubectl describe`), then previous container logs (`kubectl logs --previous`).
* For unreachable Services, check `kubectl get endpoints` immediately to rule out label selector mismatches or failing readiness probes.
* Always verify `kubectl config current-context` before applying patches or deleting namespaces in real environments.
