# DevOps Winter Arc — Day 69: Kubernetes NetworkPolicies & Zero-Trust Pod Networking

## 📌 Objective
Lock down east-west Kubernetes traffic by implementing a Zero-Trust networking model. This lab starts by observing Kubernetes' default flat network, applies a `default-deny` NetworkPolicy to isolate all Pods in a namespace, and then selectively allows only authorized Pod-to-Pod communication (`frontend` to `backend`) while keeping untrusted Pods (`intruder`) blocked.

---

## 🛠️ Cluster Setup (KinD + Calico CNI)
Standard Kubernetes clusters without a NetworkPolicy-capable CNI plugin will accept NetworkPolicy objects without enforcing them. For this lab, a local **KinD (Kubernetes in Docker)** cluster was provisioned with the default CNI disabled and **Calico v3.28.2** installed to enforce L3/L4 network rules.

```bash
# Create KinD cluster without default CNI
cat <<EOF | kind create cluster --name netpol-cluster --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  disableDefaultCNI: true
  podSubnet: 192.168.0.0/16
EOF

# Install Calico CNI
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.28.2/manifests/calico.yaml
```

---

## 📂 Repository Structure
```text
Day-69-k8s-networkpolicy/
├── workloads.yaml
├── default-deny.yaml
├── allow-frontend-to-backend.yaml
├── screenshots/
│   ├── 01-open-baseline-traffic.png
│   ├── 02-default-deny-timeout.png
│   └── 03-selective-allow-zero-trust.png
└── README.md
```

---

## 🚀 Lab Execution & Verification Stages

### Stage 1: Open Baseline (Default Flat Network)
By default, Kubernetes allows unrestricted communication between all Pods across all namespaces. After deploying `workloads.yaml`, both `frontend` and `intruder` pods were able to reach `backend-svc` and retrieve the Nginx welcome page.

```bash
kubectl apply -f workloads.yaml
kubectl exec -n netpol-lab frontend -- wget -qO- --timeout=2 http://backend-svc
kubectl exec -n netpol-lab intruder -- wget -qO- --timeout=2 http://backend-svc
```

![Open Baseline Traffic](screenshots/01-open-baseline-traffic.png)

---

### Stage 2: Default-Deny Ingress Isolation
Applying `default-deny.yaml` (`podSelector: {}` with `policyTypes: [Ingress]`) selects all Pods in the `netpol-lab` namespace and drops all incoming traffic not explicitly permitted. Both `frontend` and `intruder` connections timed out.

```bash
kubectl apply -f default-deny.yaml
kubectl exec -n netpol-lab frontend -- wget -qO- --timeout=2 http://backend-svc
kubectl exec -n netpol-lab intruder -- wget -qO- --timeout=2 http://backend-svc
```

![Default Deny Timeout](screenshots/02-default-deny-timeout.png)

---

### Stage 3: Selective Zero-Trust Allow
Applying `allow-frontend-to-backend.yaml` creates an additive rule allowing ingress traffic on TCP port `8080` strictly from Pods labeled `role: frontend` to Pods labeled `role: backend`. As a result, `frontend` succeeded while `intruder` remained blocked.

```bash
kubectl apply -f allow-frontend-to-backend.yaml
kubectl exec -n netpol-lab frontend -- wget -qO- --timeout=2 http://backend-svc
kubectl exec -n netpol-lab intruder -- wget -qO- --timeout=2 http://backend-svc
```

![Selective Allow Zero-Trust](screenshots/03-selective-allow-zero-trust.png)

---

## 📝 Submission Checklist & Technical Explanations

### 1. Why does `allow-frontend-to-backend.yaml` specify port `8080` instead of the Service port `80`?
Kubernetes NetworkPolicies evaluate traffic at the **Pod/Container level**, not the Service level. When a Pod sends traffic to `backend-svc` on port `80`, `kube-proxy` (via iptables/IPVS) performs DNAT (Destination Network Address Translation) and translates the destination port to the container's `targetPort` (`8080`) *before* the packet reaches the destination Pod's network interface where the CNI enforces the NetworkPolicy. Specifying port `80` in the NetworkPolicy would cause silent packet drops because the container listens on `8080`.

---

### 2. Reference YAML Snippet: Allowing Egress DNS Traffic (UDP/TCP 53) to CoreDNS
When a default-deny Egress policy is applied, Pods cannot resolve Kubernetes Service names (`backend-svc`) because DNS queries to CoreDNS are blocked. The following policy explicitly permits DNS resolution:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns-egress
  namespace: netpol-lab
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
      podSelector:
        matchLabels:
          k8s-app: kube-dns
    ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
```

---

### 3. What happens if you apply a NetworkPolicy to a cluster whose CNI does not support NetworkPolicies?
The Kubernetes API server will still accept the manifest and create the `NetworkPolicy` resource without throwing any errors (`networkpolicy.networking.k8s.io/... created`). However, **the policy will have zero enforcement effect**—all Pods will continue communicating freely over the flat network because there is no underlying CNI dataplane controller (like Calico or Cilium) translating those rules into iptables/eBPF filters.

---

### 4. YAML Indentation Difference: `AND` vs. `OR` in `ingress.from`
In Kubernetes NetworkPolicies, list items (`-`) under `from:` determine whether selectors are combined with logical **AND** or logical **OR**:

* **Logical AND (Single list item — no dash before the second selector):** Both conditions must be true simultaneously (e.g., Pod must have `role: frontend` **AND** reside in a namespace labeled `env: prod`).
  ```yaml
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          env: prod
      podSelector:
        matchLabels:
          role: frontend
  ```

* **Logical OR (Separate list items — extra dash `-` before each selector):** Traffic is allowed if *either* condition is met (e.g., *any* Pod in namespace `env: prod` **OR** any Pod labeled `role: frontend` in the policy's own namespace).
  ```yaml
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          env: prod
    - podSelector:
        matchLabels:
          role: frontend
  ```

---

## 🧹 Cleanup
After verifying all stages and capturing outputs, all lab resources were cleaned up to leave the environment clean:
```bash
kubectl delete namespace netpol-lab
```
