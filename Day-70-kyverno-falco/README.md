# Day 70: Policy-as-Code with Kyverno & Runtime Security with Falco

## Objective
Implement Kubernetes **Policy-as-Code (PaC)** guardrails using **Kyverno** to validate Pod specifications at admission time, and study how **Falco** monitors Linux kernel system calls via eBPF to detect anomalous runtime behavior. This lab runs locally via the Kyverno CLI with zero cloud infrastructure or cost.

---

## Folder Structure
```text
day70-kyverno-falco/
├── require-non-root.yaml   # Kyverno ClusterPolicy enforcing non-root execution & resource limits
├── bad-pod.yaml            # Non-compliant Pod manifest (violates both policy rules)
├── good-pod.yaml           # Compliant Pod manifest (passes both policy rules)
├── screenshots/
│   ├── 01-bad-pod-fail.png # Kyverno CLI output showing bad-pod.yaml failing both rules
│   └── 02-good-pod-pass.png# Kyverno CLI output showing good-pod.yaml passing both rules
└── README.md               # Lab documentation, checklist explanations, and interview Q&A
```

---

## Lab Implementation & Verification

### 1. Kyverno Policy (`require-non-root.yaml`)
The `ClusterPolicy` enforces two security controls across all Pods:
* **`check-run-as-non-root`**: Ensures `spec.containers[*].securityContext.runAsNonRoot` is explicitly set to `true`.
* **`check-resource-limits`**: Ensures CPU and memory limits are defined on every container to prevent noisy-neighbor resource exhaustion.

### 2. Offline Validation Commands
```bash
# Test non-compliant Pod (Expected: pass: 0, fail: 2)
kyverno apply require-non-root.yaml --resource bad-pod.yaml

# Test compliant Pod (Expected: pass: 2, fail: 0)
kyverno apply require-non-root.yaml --resource good-pod.yaml
```

### 3. Verification Screenshots
* **Non-Compliant Pod Blocked (`bad-pod.yaml`):** `screenshots/01-bad-pod-fail.png`
* **Compliant Pod Admitted (`good-pod.yaml`):** `screenshots/02-good-pod-pass.png`

---

## Submission Checklist Explanations

### 1. `validationFailureAction: Audit` vs. `Enforce` (And Safe Rollout Strategy)
* **`Audit` Mode:** Evaluates incoming resources against the policy and logs violations in `PolicyReport` objects, **without blocking** resource creation or updates.
* **`Enforce` Mode:** Actively rejects non-compliant API requests at the Kubernetes Admission Controller phase, preventing insecure workloads from being scheduled.
* **Why Roll Out in `Audit` First:** Applying a strict `Enforce` policy immediately in production can break existing CI/CD pipelines, third-party Helm charts, or critical controllers that have not yet declared security contexts or resource limits. Rolling out in `Audit` mode first gives platform teams visibility into existing compliance gaps so workloads can be remediated safely before enforcing hard blocks.

### 2. Difference Between Kyverno's `validate`, `mutate`, and `verifyImages` Rules
* **`validate`:** Inspects resource configurations against a defined pattern or condition and either allows or denies the request (or reports it in `Audit` mode).
* **`mutate`:** Automatically modifies or patches incoming resources on the fly (e.g., injecting default labels, adding `automountServiceAccountToken: false`, or setting default security contexts).
* **`verifyImages`:** Checks container image cryptographic signatures (e.g., via Sigstore Cosign) and attestations against trusted public keys or keyless OIDC issuers before allowing a Pod to pull and run the image.

### 3. How Falco Detects Runtime Threats Using Linux Syscalls and eBPF
* All containers on a Linux host share the underlying host OS kernel. Whenever an application inside a container performs an action—such as spawning a process, opening a file, or establishing a network socket—it invokes a **Linux system call (syscall)**.
* **Falco** hooks into the kernel using an **eBPF (Extended Berkeley Packet Filter)** probe (or kernel module) to capture a real-time stream of syscalls with minimal overhead and without modifying application code.
* Falco's userspace engine enriches these syscall events with Kubernetes metadata (Pod name, namespace, container image) and evaluates them against YAML rules—triggering alerts immediately if suspicious behavior occurs (e.g., an interactive shell `bash`/`sh` spawned inside a container or unauthorized reads of `/etc/shadow`).

### 4. Why Both Preventive (Kyverno) and Detective (Falco) Controls Are Needed Together
* **Preventive controls (Kyverno)** act as a gatekeeper before a workload runs, eliminating known misconfigurations (root containers, missing limits, untrusted images). However, admission controllers only inspect static manifest configurations at deploy time.
* Even a fully compliant Pod can harbor an application-level vulnerability (such as Remote Code Execution or SQL injection). Hours after deployment, an attacker can exploit the running app to spawn a shell, download malware, or exfiltrate secrets.
* **Detective controls (Falco)** continuously watch runtime behavior inside the container to catch post-deployment compromises that bypass static admission checks, forming a true **Defense-in-Depth** posture.

---

## Defense-in-Depth Security Layers

| Security Layer | Tool Example | Control Type | What It Catches |
| :--- | :--- | :--- | :--- |
| **CI Pipeline** | Gitleaks, Trivy | Preventive (Shift-Left) | Hardcoded secrets, vulnerable base image CVEs, IaC misconfigurations |
| **Admission Control** | Kyverno, OPA Gatekeeper | Preventive (Cluster Gate) | Root containers, missing resource limits, untrusted registries, unsigned images |
| **Runtime Security** | Falco | Detective (Kernel / eBPF) | Interactive shells (`kubectl exec`), crypto-miners, sensitive file reads (`/etc/shadow`) |

---

## Interview Questions & Answers

### 1. What is Policy-as-Code in Kubernetes, and how does an Admission Controller enforce it?
Policy-as-Code (PaC) is the practice of defining, versioning, and testing security, compliance, and operational rules in machine-readable files (such as YAML in Kyverno or Rego in OPA) stored in Git. In Kubernetes, the API Server intercepts requests after authentication and authorization and forwards them to registered **Admission Controllers** (via webhooks) before persisting objects to `etcd`. If a policy check fails, the Admission Controller rejects the API request with a clear error message.

### 2. What is the difference between a Validating Admission Webhook and a Mutating Admission Webhook?
* **Mutating Admission Webhook:** Runs **first** in the admission chain and can modify the incoming Kubernetes object (e.g., injecting sidecar containers, adding default labels, or setting `runAsNonRoot: true`).
* **Validating Admission Webhook:** Runs **after** mutation completes so it can evaluate the final state of the object. It cannot alter the resource; it only returns `allowed: true` or `allowed: false`.

### 3. Why should you deploy a new Kyverno policy in `Audit` mode before switching to `Enforce` mode in production?
Deploying directly in `Enforce` mode risks causing immediate deployment outages if legacy applications, third-party operators, or system components do not meet the new rules. Starting in `Audit` mode generates `PolicyReport` entries without blocking traffic, allowing teams to identify non-compliant workloads, exclude critical namespaces (like `kube-system`), and fix manifests gradually.

### 4. How does Kyverno close the software supply-chain loop with Cosign image signatures?
In the CI/CD pipeline, container images are built, scanned, and cryptographically signed using **Sigstore Cosign**, storing the signature alongside the image in the OCI registry. Kyverno's `verifyImages` rule intercepts Pod creation requests at the cluster gate and verifies the image signature against the organization's public key or OIDC identity—blocking any tampered, unverified, or manually pushed images from running in the cluster.

### 5. What is Falco, and how does it detect suspicious activity inside a container without modifying the application code?
Falco is a CNCF runtime security tool that monitors kernel-level system calls across the host node using an eBPF probe. Because every container relies on the host Linux kernel for process execution, file access, and networking, Falco observes all container activity externally at the kernel boundary—requiring zero SDKs, sidecars, or code changes inside the application.

### 6. Give two examples of runtime events that Falco can alert on which Admission Control cannot prevent.
1. **Interactive Shell Spawned in a Container:** An attacker exploits a web application vulnerability (RCE) or runs `kubectl exec` to launch `/bin/sh` or `/bin/bash` inside a running container.
2. **Sensitive File Access or Unexpected Outbound Connection:** A compromised container process attempts to read `/etc/shadow` or establishes an outbound connection to a known Command-and-Control (C2) IP address.

### 7. How do RBAC, Network Policies, Kyverno, and Falco work together to form Defense-in-Depth?
* **RBAC:** Controls *who* (users and service accounts) is authorized to perform specific actions on Kubernetes API resources.
* **Kyverno (Admission Control):** Enforces *how* workloads are configured before they run (non-root, resource limits, signed images).
* **Network Policies:** Restricts *where* Pods can communicate on the network (east-west and north-south traffic isolation).
* **Falco (Runtime Security):** Monitors *what* processes actually do inside running containers at the kernel level, alerting immediately if an attacker breaches the outer layers.

---

## Cleanup & Safety Note
* This lab was executed offline using the **Kyverno CLI**—no Kubernetes clusters were spun up, and **$0.00 in cloud resources** were used.
* If running in a live cluster, clean up test manifests using:
  ```bash
  kubectl delete -f good-pod.yaml
  kubectl delete -f require-non-root.yaml
  ```
* Always exclude critical system namespaces (such as `kube-system`) when enabling strict `Enforce` policies in production.# Day 70: Policy-as-Code with Kyverno & Runtime Security with Falco

## Objective
Implement Kubernetes **Policy-as-Code (PaC)** guardrails using **Kyverno** to validate Pod specifications at admission time, and study how **Falco** monitors Linux kernel system calls via eBPF to detect anomalous runtime behavior. This lab runs locally via the Kyverno CLI with zero cloud infrastructure or cost.

---

## Folder Structure
```text
day70-kyverno-falco/
├── require-non-root.yaml   # Kyverno ClusterPolicy enforcing non-root execution & resource limits
├── bad-pod.yaml            # Non-compliant Pod manifest (violates both policy rules)
├── good-pod.yaml           # Compliant Pod manifest (passes both policy rules)
├── screenshots/
│   ├── 01-bad-pod-fail.png # Kyverno CLI output showing bad-pod.yaml failing both rules
│   └── 02-good-pod-pass.png# Kyverno CLI output showing good-pod.yaml passing both rules
└── README.md               # Lab documentation, checklist explanations, and interview Q&A
```

---

## Lab Implementation & Verification

### 1. Kyverno Policy (`require-non-root.yaml`)
The `ClusterPolicy` enforces two security controls across all Pods:
* **`check-run-as-non-root`**: Ensures `spec.containers[*].securityContext.runAsNonRoot` is explicitly set to `true`.
* **`check-resource-limits`**: Ensures CPU and memory limits are defined on every container to prevent noisy-neighbor resource exhaustion.

### 2. Offline Validation Commands
```bash
# Test non-compliant Pod (Expected: pass: 0, fail: 2)
kyverno apply require-non-root.yaml --resource bad-pod.yaml

# Test compliant Pod (Expected: pass: 2, fail: 0)
kyverno apply require-non-root.yaml --resource good-pod.yaml
```

### 3. Verification Screenshots
* **Non-Compliant Pod Blocked (`bad-pod.yaml`):** `screenshots/01-bad-pod-fail.png`
* **Compliant Pod Admitted (`good-pod.yaml`):** `screenshots/02-good-pod-pass.png`

---

## Submission Checklist Explanations

### 1. `validationFailureAction: Audit` vs. `Enforce` (And Safe Rollout Strategy)
* **`Audit` Mode:** Evaluates incoming resources against the policy and logs violations in `PolicyReport` objects, **without blocking** resource creation or updates.
* **`Enforce` Mode:** Actively rejects non-compliant API requests at the Kubernetes Admission Controller phase, preventing insecure workloads from being scheduled.
* **Why Roll Out in `Audit` First:** Applying a strict `Enforce` policy immediately in production can break existing CI/CD pipelines, third-party Helm charts, or critical controllers that have not yet declared security contexts or resource limits. Rolling out in `Audit` mode first gives platform teams visibility into existing compliance gaps so workloads can be remediated safely before enforcing hard blocks.

### 2. Difference Between Kyverno's `validate`, `mutate`, and `verifyImages` Rules
* **`validate`:** Inspects resource configurations against a defined pattern or condition and either allows or denies the request (or reports it in `Audit` mode).
* **`mutate`:** Automatically modifies or patches incoming resources on the fly (e.g., injecting default labels, adding `automountServiceAccountToken: false`, or setting default security contexts).
* **`verifyImages`:** Checks container image cryptographic signatures (e.g., via Sigstore Cosign) and attestations against trusted public keys or keyless OIDC issuers before allowing a Pod to pull and run the image.

### 3. How Falco Detects Runtime Threats Using Linux Syscalls and eBPF
* All containers on a Linux host share the underlying host OS kernel. Whenever an application inside a container performs an action—such as spawning a process, opening a file, or establishing a network socket—it invokes a **Linux system call (syscall)**.
* **Falco** hooks into the kernel using an **eBPF (Extended Berkeley Packet Filter)** probe (or kernel module) to capture a real-time stream of syscalls with minimal overhead and without modifying application code.
* Falco's userspace engine enriches these syscall events with Kubernetes metadata (Pod name, namespace, container image) and evaluates them against YAML rules—triggering alerts immediately if suspicious behavior occurs (e.g., an interactive shell `bash`/`sh` spawned inside a container or unauthorized reads of `/etc/shadow`).

### 4. Why Both Preventive (Kyverno) and Detective (Falco) Controls Are Needed Together
* **Preventive controls (Kyverno)** act as a gatekeeper before a workload runs, eliminating known misconfigurations (root containers, missing limits, untrusted images). However, admission controllers only inspect static manifest configurations at deploy time.
* Even a fully compliant Pod can harbor an application-level vulnerability (such as Remote Code Execution or SQL injection). Hours after deployment, an attacker can exploit the running app to spawn a shell, download malware, or exfiltrate secrets.
* **Detective controls (Falco)** continuously watch runtime behavior inside the container to catch post-deployment compromises that bypass static admission checks, forming a true **Defense-in-Depth** posture.

---

## Defense-in-Depth Security Layers

| Security Layer | Tool Example | Control Type | What It Catches |
| :--- | :--- | :--- | :--- |
| **CI Pipeline** | Gitleaks, Trivy | Preventive (Shift-Left) | Hardcoded secrets, vulnerable base image CVEs, IaC misconfigurations |
| **Admission Control** | Kyverno, OPA Gatekeeper | Preventive (Cluster Gate) | Root containers, missing resource limits, untrusted registries, unsigned images |
| **Runtime Security** | Falco | Detective (Kernel / eBPF) | Interactive shells (`kubectl exec`), crypto-miners, sensitive file reads (`/etc/shadow`) |

---

## Interview Questions & Answers

### 1. What is Policy-as-Code in Kubernetes, and how does an Admission Controller enforce it?
Policy-as-Code (PaC) is the practice of defining, versioning, and testing security, compliance, and operational rules in machine-readable files (such as YAML in Kyverno or Rego in OPA) stored in Git. In Kubernetes, the API Server intercepts requests after authentication and authorization and forwards them to registered **Admission Controllers** (via webhooks) before persisting objects to `etcd`. If a policy check fails, the Admission Controller rejects the API request with a clear error message.

### 2. What is the difference between a Validating Admission Webhook and a Mutating Admission Webhook?
* **Mutating Admission Webhook:** Runs **first** in the admission chain and can modify the incoming Kubernetes object (e.g., injecting sidecar containers, adding default labels, or setting `runAsNonRoot: true`).
* **Validating Admission Webhook:** Runs **after** mutation completes so it can evaluate the final state of the object. It cannot alter the resource; it only returns `allowed: true` or `allowed: false`.

### 3. Why should you deploy a new Kyverno policy in `Audit` mode before switching to `Enforce` mode in production?
Deploying directly in `Enforce` mode risks causing immediate deployment outages if legacy applications, third-party operators, or system components do not meet the new rules. Starting in `Audit` mode generates `PolicyReport` entries without blocking traffic, allowing teams to identify non-compliant workloads, exclude critical namespaces (like `kube-system`), and fix manifests gradually.

### 4. How does Kyverno close the software supply-chain loop with Cosign image signatures?
In the CI/CD pipeline, container images are built, scanned, and cryptographically signed using **Sigstore Cosign**, storing the signature alongside the image in the OCI registry. Kyverno's `verifyImages` rule intercepts Pod creation requests at the cluster gate and verifies the image signature against the organization's public key or OIDC identity—blocking any tampered, unverified, or manually pushed images from running in the cluster.

### 5. What is Falco, and how does it detect suspicious activity inside a container without modifying the application code?
Falco is a CNCF runtime security tool that monitors kernel-level system calls across the host node using an eBPF probe. Because every container relies on the host Linux kernel for process execution, file access, and networking, Falco observes all container activity externally at the kernel boundary—requiring zero SDKs, sidecars, or code changes inside the application.

### 6. Give two examples of runtime events that Falco can alert on which Admission Control cannot prevent.
1. **Interactive Shell Spawned in a Container:** An attacker exploits a web application vulnerability (RCE) or runs `kubectl exec` to launch `/bin/sh` or `/bin/bash` inside a running container.
2. **Sensitive File Access or Unexpected Outbound Connection:** A compromised container process attempts to read `/etc/shadow` or establishes an outbound connection to a known Command-and-Control (C2) IP address.

### 7. How do RBAC, Network Policies, Kyverno, and Falco work together to form Defense-in-Depth?
* **RBAC:** Controls *who* (users and service accounts) is authorized to perform specific actions on Kubernetes API resources.
* **Kyverno (Admission Control):** Enforces *how* workloads are configured before they run (non-root, resource limits, signed images).
* **Network Policies:** Restricts *where* Pods can communicate on the network (east-west and north-south traffic isolation).
* **Falco (Runtime Security):** Monitors *what* processes actually do inside running containers at the kernel level, alerting immediately if an attacker breaches the outer layers.

---

## Cleanup & Safety Note
* This lab was executed offline using the **Kyverno CLI**—no Kubernetes clusters were spun up, and **$0.00 in cloud resources** were used.
* If running in a live cluster, clean up test manifests using:
  ```bash
  kubectl delete -f good-pod.yaml
  kubectl delete -f require-non-root.yaml
  ```
* Always exclude critical system namespaces (such as `kube-system`) when enabling strict `Enforce` policies in production.
