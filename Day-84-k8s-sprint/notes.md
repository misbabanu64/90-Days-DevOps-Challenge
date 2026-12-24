# Day 84: Kubernetes Interview Sprint Notes

## 1. Request flow of `kubectl apply -f deploy.yaml`
`kubectl` → `kube-apiserver` (auth/authz/admission) → stores state in `etcd` → `kube-controller-manager` sees desired vs actual state and creates Pods → `kube-scheduler` assigns Pods to a worker node → `kubelet` on that node pulls image via `containerd` and starts the container → `kube-proxy` updates network rules.

## 2. Deployment vs StatefulSet vs DaemonSet
- **Deployment:** Stateless apps (e.g., Nginx/Node.js web API). Pods are interchangeable.
- **StatefulSet:** Stateful apps needing stable network ID & dedicated PVC per Pod (e.g., PostgreSQL, Kafka).
- **DaemonSet:** Runs one Pod per node (e.g., Fluentd log collector, Prometheus Node Exporter).

## 3. Exit Code 137 & CPU vs Memory limits
- **Exit Code 137:** `OOMKilled` — container exceeded its memory limit and the Linux kernel killed it.
- **CPU limit:** Throttled (app slows down, does not restart).
- **Memory limit:** Not compressible — container gets OOMKilled.

## 4. Probes (liveness, readiness, startup)
- **startupProbe:** Checks if slow-starting app has finished booting before liveness/readiness take over.
- **livenessProbe:** Checks if container is alive; if it fails, kubelet restarts the container.
- **readinessProbe:** Checks if Pod is ready for traffic; if it fails, Pod IP is removed from Service endpoints (no traffic sent to it).

## 5. Ingress returns 502 Bad Gateway with 3 healthy Pods
Debugging order:
1. Check Ingress rules, path, and backend service/port (`kubectl describe ingress`).
2. Check Service endpoints (`kubectl get endpoints`) and selector/targetPort match.
3. Verify the app is actually listening on the configured `targetPort` inside the Pod (`kubectl exec` / logs).
4. Check NetworkPolicies or TLS/health check misconfigurations.

## 6. How Kubernetes DNS works & debugging
- CoreDNS runs in `kube-system` and resolves `<service>.<namespace>.svc.cluster.local`.
- Debug: check `kubectl get pods -n kube-system`, inspect `/etc/resolv.conf` inside the Pod, run `nslookup kubernetes.default`, and check Egress NetworkPolicies for port 53 (UDP/TCP).

## 7. PV, PVC, and StorageClass (dynamic provisioning)
- **StorageClass** defines the provisioner (e.g., AWS EBS CSI) and volume type.
- **PVC** is a user's request for storage referencing a StorageClass.
- **PV** is the actual storage volume dynamically created and bound to the PVC.

## 8. Graceful Pod termination
1. Pod is marked `Terminating` and removed from Service endpoints simultaneously.
2. `preStop` hook runs (if configured).
3. `SIGTERM` is sent to the container process.
4. Waits up to `terminationGracePeriodSeconds` (default 30s).
5. If still running, `SIGKILL` forcefully stops it.

## 9. PDB & topologySpreadConstraints
- **PodDisruptionBudget (PDB):** Limits how many Pods can be voluntarily down at once during node drains/upgrades (`minAvailable` / `maxUnavailable`).
- **topologySpreadConstraints:** Spreads Pods evenly across nodes or Availability Zones to survive AZ failures.

## 10. HPA vs Cluster Autoscaler / Karpenter
- **HPA:** Scales **Pods** horizontally based on CPU/memory/custom metrics.
- **Cluster Autoscaler / Karpenter:** Scales **Nodes** when Pods are `Pending` due to insufficient cluster capacity. You need both so Pods can scale out and nodes can expand to fit them.
