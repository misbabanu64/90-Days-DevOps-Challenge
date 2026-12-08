# 🛡️ DevOps Winter Arc — Day 68: Kubernetes RBAC & Least-Privilege Security

**Assignment:** ServiceAccounts, Roles, RoleBindings & Access Auditing  
**Cluster Environment:** Local Kubernetes Cluster (`kind`) — Zero Cloud Cost  

---

## 📌 Objective
Design and enforce **least-privilege access** in Kubernetes using dedicated `ServiceAccounts`, namespace-scoped `Roles` and `RoleBindings`, hardened Pod `securityContext` settings, and `kubectl auth can-i` permission audits.

---

## 📂 Project Structure

```text
Day-68-Kubernetes-RBAC/
├── rbac.yaml
├── hardened-pod.yaml
├── screenshots/
│   ├── 01-auth-can-i-audit.png
│   └── 02-nonroot-and-no-token.png
└── README.md
```

---

## 🛠️ Practical Lab Implementation

### 1. RBAC Manifest (`rbac.yaml`)
Creates an isolated `dev-secure` namespace, a dedicated `pod-reader-sa` ServiceAccount, a read-only `Role` (`pod-reader-role`) restricted to `pods` and `pods/log`, and a `RoleBinding` (`read-pods-binding`).

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: dev-secure
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: pod-reader-sa
  namespace: dev-secure
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader-role
  namespace: dev-secure
rules:
- apiGroups: [""]
  resources: ["pods", "pods/log"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods-binding
  namespace: dev-secure
subjects:
- kind: ServiceAccount
  name: pod-reader-sa
  namespace: dev-secure
roleRef:
  kind: Role
  name: pod-reader-role
  apiGroup: rbac.authorization.k8s.io
```

### 2. Hardened Pod Manifest (`hardened-pod.yaml`)
Deploys an unprivileged Nginx Pod running as non-root (`UID 10001`), dropping all Linux capabilities, disabling privilege escalation, and preventing Kubernetes API token auto-mounting.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secure-app
  namespace: dev-secure
spec:
  serviceAccountName: pod-reader-sa
  automountServiceAccountToken: false
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
  - name: app
    image: nginxinc/nginx-unprivileged:1.27-alpine
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: false
      capabilities:
        drop: ["ALL"]
```

---

## 🔍 Permission Auditing & Security Verification

### 1. Apply Manifests
```bash
kubectl apply -f rbac.yaml
kubectl apply -f hardened-pod.yaml
kubectl get all -n dev-secure
```

### 2. RBAC Permission Audit (`kubectl auth can-i`)
```bash
# Allowed actions in dev-secure (Expected: yes)
kubectl auth can-i get pods -n dev-secure --as=system:serviceaccount:dev-secure:pod-reader-sa
# Output: yes

kubectl auth can-i get pods/log -n dev-secure --as=system:serviceaccount:dev-secure:pod-reader-sa
# Output: yes

# Denied actions in dev-secure (Expected: no)
kubectl auth can-i delete pods -n dev-secure --as=system:serviceaccount:dev-secure:pod-reader-sa
# Output: no

kubectl auth can-i get secrets -n dev-secure --as=system:serviceaccount:dev-secure:pod-reader-sa
# Output: no

# Denied cross-namespace access (Expected: no)
kubectl auth can-i get pods -n default --as=system:serviceaccount:dev-secure:pod-reader-sa
# Output: no
```

📸 **RBAC Audit Output Screenshot:**  
![RBAC Auth Audit](screenshots/01-auth-can-i-audit.png)

### 3. Non-Root Execution & Disabled Token Auto-Mount Verification
```bash
# Verify non-root UID
kubectl exec -n dev-secure secure-app -- id
# Output: uid=10001 gid=0(root) groups=0(root)

# Verify no ServiceAccount token is mounted
kubectl exec -n dev-secure secure-app -- ls /var/run/secrets/kubernetes.io/serviceaccount
# Output: ls: /var/run/secrets/kubernetes.io/serviceaccount: No such file or directory
```

📸 **Pod Hardening & Token Verification Screenshot:**  
![Non-Root and No Token](screenshots/02-nonroot-and-no-token.png)

---

## ✅ Submission Checklist Explanations

### 1. Why does `automountServiceAccountToken: false` reduce the blast radius if a container is compromised?
By default, Kubernetes mounts a ServiceAccount's JWT token at `/var/run/secrets/kubernetes.io/serviceaccount/token` inside every Pod. If an attacker exploits a vulnerability in the application (such as Remote Code Execution) and gains shell access inside the container, they can read this token and authenticate directly against the Kubernetes API server to enumerate or attack cluster resources. Setting `automountServiceAccountToken: false` ensures no API credentials exist inside the container filesystem—so even if the app is breached, the attacker cannot pivot to the Kubernetes control plane.

### 2. Difference between binding a `ClusterRole` with a `RoleBinding` vs. a `ClusterRoleBinding`
* **`ClusterRole` + `RoleBinding`:** Uses a reusable, cluster-wide permission template (`ClusterRole`) but restricts those permissions strictly to a **single namespace** (where the `RoleBinding` lives). This avoids duplicating Role definitions across multiple namespaces while maintaining namespace isolation.
* **`ClusterRole` + `ClusterRoleBinding`:** Grants those permissions across **every namespace in the entire cluster** as well as cluster-scoped resources (like `Nodes` and `PersistentVolumes`). This should be used very sparingly because a compromise grants cluster-wide reach.

### 3. Why is granting `get secrets` or `pods/exec` broadly a major privilege-escalation risk?
* **`get secrets`:** Kubernetes Secrets store sensitive data like database passwords, TLS private keys, cloud credentials, and ServiceAccount tokens (including high-privilege tokens). Reading Secrets allows an attacker to harvest credentials and escalate privileges across the cluster and external cloud infrastructure.
* **`pods/exec`:** Allows a user to execute arbitrary commands inside any running container in that namespace. If another Pod in that namespace is mounted with a high-privilege ServiceAccount token or sensitive environment variables/secrets, an attacker can `exec` into that Pod, steal its token/credentials, and assume its higher permissions.

---

## 🎯 Interview Questions & Answers

### Q1. Explain the difference between Authentication, Authorization (RBAC), and Admission Control in Kubernetes.
Every request to the Kubernetes API server goes through three sequential stages:
1. **Authentication (Who are you?):** Verifies the identity of the caller using client certificates, bearer tokens (ServiceAccounts), or OIDC tokens. If invalid, the request is rejected (`401 Unauthorized`).
2. **Authorization / RBAC (What are you allowed to do?):** Evaluates whether the authenticated identity has permission to perform the requested verb (`get`, `create`, `delete`, etc.) on the target resource (`pods`, `secrets`) in that namespace. If not permitted, it is rejected (`403 Forbidden`).
3. **Admission Control (Is this request safe/compliant?):** Intercepts authorized requests before persistence to `etcd`. Validating and Mutating Admission Controllers (e.g., Pod Security Admission, OPA Gatekeeper) enforce security policies, inject defaults, or reject non-compliant configurations.

### Q2. How do `Role`, `ClusterRole`, `RoleBinding`, and `ClusterRoleBinding` relate to each other?
* **`Role` & `ClusterRole` define *what* actions are allowed** (rules containing `apiGroups`, `resources`, and `verbs`). A `Role` is namespace-scoped, while a `ClusterRole` is cluster-scoped.
* **`RoleBinding` & `ClusterRoleBinding` define *who* gets those permissions** by linking a subject (`User`, `Group`, or `ServiceAccount`) to a `Role` or `ClusterRole`. A `RoleBinding` applies permissions within one namespace, whereas a `ClusterRoleBinding` applies them across the entire cluster.

### Q3. Why should every application use its own dedicated `ServiceAccount` instead of the namespace's `default` ServiceAccount?
If multiple workloads share the `default` ServiceAccount, any RBAC permissions granted to `default` are automatically inherited by every Pod in that namespace. Using a dedicated ServiceAccount per application enforces **least privilege** and **blast-radius isolation**: each workload gets only the exact permissions it needs, and revoking or auditing access for one app does not affect others.

### Q4. What does `automountServiceAccountToken: false` do, and when should you enable it?
It prevents the kubelet from mounting the ServiceAccount's API bearer token into `/var/run/secrets/kubernetes.io/serviceaccount` inside the Pod. You should enable it for **all workloads that do not need to communicate directly with the Kubernetes API** (such as standard web servers, frontend apps, stateless microservices, and databases).

### Q5. How do you test whether a specific user or ServiceAccount has permission to perform an action without logging in as them?
Using Kubernetes RBAC impersonation via `kubectl auth can-i`:
```bash
kubectl auth can-i <verb> <resource> -n <namespace> --as=system:serviceaccount:<namespace>:<sa-name>
```
This evaluates the active RBAC policies and returns `yes` or `no` without requiring the target account's credentials.

### Q6. Why is giving a developer `pods/exec` or `create pods` permission in a namespace potentially equivalent to reading Secrets in that namespace?
* With **`create pods`**, a user can deploy a malicious Pod configured to mount any `Secret` in that namespace as a volume or environment variable, and then read its contents.
* With **`pods/exec`**, a user can exec into an existing Pod that already has Secrets mounted or uses a more privileged ServiceAccount, extracting those Secrets or tokens directly from inside the container.

### Q7. What do `runAsNonRoot: true`, `allowPrivilegeEscalation: false`, and `capabilities: drop: ["ALL"]` protect against?
* **`runAsNonRoot: true`:** Ensures the container fails to start if its image attempts to run as `UID 0` (`root`), reducing the impact of container breakout vulnerabilities.
* **`allowPrivilegeEscalation: false`:** Sets the Linux kernel `no_new_privs` flag on the process, preventing child processes from gaining more privileges than their parent (e.g., via `setuid` binaries or `sudo`).
* **`capabilities: drop: ["ALL"]`:** Strips all default Linux kernel capabilities (such as `NET_RAW`, `SYS_ADMIN`, `CHOWN`), dramatically shrinking the kernel attack surface available to a compromised container process.

---

## 🧹 Cleanup & Cost Note
After completing verification and capturing screenshots, all lab resources were cleaned up safely:
```bash
kubectl delete namespace dev-secure
kind delete cluster --name day68-cluster
```
* **Cost:** `$0.00` (Executed entirely on a local `kind` cluster).
