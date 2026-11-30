# Day 60: GitOps with ArgoCD, Helm & Kustomize

**DevOps Winter Arc — 90 Days Challenge**  
**Assignment:** Declarative Continuous Delivery from Git  
**Tech Stack:** Kubernetes, Kustomize, Helm, ArgoCD, Git/GitHub

---

## Objective
Build a GitOps-ready Kubernetes configuration repository using **Kustomize** overlays (`dev` and `prod`), define an **ArgoCD Application** manifest with automated sync and self-healing (`prune: true`, `selfHeal: true`), validate manifests offline via CLI, and inspect **Helm** chart structure, linting, and template rendering.

---

## Repository Structure

    Day-60-gitops-argocd/
    ├── base/
    │   ├── deployment.yaml          # Core Nginx Deployment manifest (1 replica)
    │   ├── service.yaml             # Core ClusterIP Service manifest (Port 80)
    │   └── kustomization.yaml       # Base Kustomize resource list
    ├── overlays/
    │   ├── dev/
    │   │   ├── kustomization.yaml   # Dev overlay (namePrefix: dev-)
    │   │   └── replica-patch.yaml   # Strategic merge patch (replicas: 1)
    │   └── prod/
    │       ├── kustomization.yaml   # Prod overlay (namePrefix: prod-)
    │       └── replica-patch.yaml   # Strategic merge patch (replicas: 3)
    ├── argocd/
    │   └── application-dev.yaml     # ArgoCD Application CRD with automated sync & selfHeal
    ├── screenshots/
    │   ├── 01-kustomize-output.png
    │   ├── 02-helm-lint-template.png
    │   └── 03-offline-validation.png
    └── README.md

---

## Core Concepts Learned

### 1. GitOps Core Principles
1. **Declarative:** The entire desired state of the infrastructure and applications is described declaratively using Kubernetes YAML manifests.
2. **Versioned and Immutable:** The desired state is stored in Git, providing a single source of truth, full audit history, and instant rollbacks.
3. **Pulled Automatically:** Software agents (such as ArgoCD) running inside the cluster automatically pull the desired state declarations from Git.
4. **Continuously Reconciled:** Agents continuously observe the live cluster state and reconcile any configuration drift back to the desired state defined in Git.

### 2. Push-Based CI/CD vs. Pull-Based GitOps
| Feature | Push-Based CI/CD (Traditional) | Pull-Based GitOps (ArgoCD) |
| :--- | :--- | :--- |
| **Deployment Trigger** | External CI pipeline (Jenkins/GitHub Actions) pushes changes using `kubectl apply` | In-cluster GitOps operator (ArgoCD) polls Git and pulls changes automatically |
| **Cluster Credentials** | Kubeconfig / admin tokens must be stored in external CI secrets | Cluster credentials stay strictly inside the cluster; external CI has zero cluster access |
| **Drift Detection** | None after pipeline completes; manual cluster changes go unnoticed | Continuous loop detects manual changes (`OutOfSync`) and auto-heals them |
| **Security Posture** | Higher attack surface if CI runner or secrets are compromised | Reduced attack surface; outbound-only polling from cluster to Git |

### 3. Repository Separation
* **Application Repository (Source Code + CI):** Contains application source code, unit tests, `Dockerfile`, and CI workflows that build and push container images to a registry.
* **GitOps Repository (Kubernetes Manifests):** Contains environment-specific Kubernetes, Kustomize, and Helm manifests watched by ArgoCD. Separating them prevents infinite CI loops and isolates code commits from deployment audit logs.

### 4. Production Reference Architecture
In production EKS GitOps platforms, CI (GitHub Actions) builds and pushes the container image to ECR, then commits the updated image tag to the GitOps repository. ArgoCD detects the new Git commit and reconciles the cluster automatically—ensuring CI never needs direct `kubectl` credentials to production.

---

## Practical Implementation & Manifests

### 1. Base Manifests (`base/`)
* **`base/deployment.yaml`**: Defines `web-app` Deployment running `nginx:1.27-alpine` on container port `80` with `replicas: 1`.
* **`base/service.yaml`**: Exposes `web-app` internally on port `80` (`targetPort: 80`).
* **`base/kustomization.yaml`**: Bundles `deployment.yaml` and `service.yaml` as base resources.

### 2. Environment Overlays (`overlays/dev/` & `overlays/prod/`)
* **Dev Overlay (`overlays/dev/`):** Applies `namePrefix: dev-` and patches `replicas: 1`.
* **Prod Overlay (`overlays/prod/`):** Applies `namePrefix: prod-` and patches `replicas: 3`.

### 3. ArgoCD Application Manifest (`argocd/application-dev.yaml`)

    apiVersion: argoproj.io/v1alpha1
    kind: Application
    metadata:
      name: web-app-dev
      namespace: argocd
    spec:
      project: default
      source:
        repoURL: https://github.com/misbabanu64/90-Days-DevOps-Challenge.git
        targetRevision: main
        path: Day-60-gitops-argocd/overlays/dev
      destination:
        server: https://kubernetes.default.svc
        namespace: dev
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
        syncOptions:
          - CreateNamespace=true

---

## Validation, Outputs & Screenshots

### 1. Kustomize Rendered Manifests (`dev` vs. `prod`)
Commands executed:

    kubectl kustomize overlays/dev
    kubectl kustomize overlays/prod

* **Dev Output:** Renders `Service/dev-web-app` and `Deployment/dev-web-app` with `spec.replicas: 1`.
* **Prod Output:** Renders `Service/prod-web-app` and `Deployment/prod-web-app` with `spec.replicas: 3`.

![Kustomize Output](screenshots/01-kustomize-output.png)

### 2. Local Helm Chart Linting & Offline Template Rendering
Commands executed:

    helm create demo-chart
    helm lint demo-chart
    helm template demo-release ./demo-chart --set replicaCount=2

* `helm lint` passed with `1 chart(s) linted, 0 chart(s) failed`.
* `helm template` rendered Kubernetes manifests offline with `replicas: 2`.
* Temporary `demo-chart/` directory was deleted after validation.

![Helm Lint and Template Output](screenshots/02-helm-lint-template.png)

### 3. Offline CLI Validation & ArgoCD Drift Reconciliation Walkthrough
Commands executed:

    kubectl kustomize overlays/dev > /dev/null && echo "DEV Overlay: VALID"
    kubectl kustomize overlays/prod > /dev/null && echo "PROD Overlay: VALID"

![Offline Validation Output](screenshots/03-offline-validation.png)

**How ArgoCD Reconciles Configuration Drift (`selfHeal: true`):**
1. **Desired State Sync:** ArgoCD pulls `Day-60-gitops-argocd/overlays/dev` from the `main` branch and deploys `dev-web-app` with `replicas: 1` into the `dev` namespace.
2. **Manual Drift Event:** If an engineer manually alters the live cluster using `kubectl scale deployment dev-web-app -n dev --replicas=4`, the live state diverges from Git.
3. **Detection (`OutOfSync`):** ArgoCD's application controller continuously compares live cluster resources against the Git commit state and flags the resource status as `OutOfSync`.
4. **Automatic Remediation:** Because `selfHeal: true` is configured under `syncPolicy.automated`, ArgoCD immediately triggers an automated reconciliation sync and scales `dev-web-app` back down to `1` replica without manual intervention.

---

## Helm vs. Kustomize Comparison

| Dimension | Helm | Kustomize |
| :--- | :--- | :--- |
| **Approach** | Package manager using Go templates and `values.yaml` | Template-free YAML overlays and strategic merge patches |
| **Best Used For** | Distributing reusable charts and installing third-party stacks (Prometheus, ArgoCD) | Customizing in-house application manifests across `dev`, `staging`, and `prod` |
| **Release Tracking** | Tracks chart versions and release history inside the cluster | Stateless manifest generator; Git commit history tracks state |

**When to Combine Both:**  
Use **Helm** to render upstream third-party charts offline (`helm template`), and pass that rendered YAML as a base into **Kustomize** overlays to apply environment-specific patches (custom labels, annotations, or sidecars) without forking the upstream chart.

---

## Interview Questions & Answers

1. **What is GitOps, and what are its four core principles?**  
   GitOps is an operational framework that applies DevOps best practices to infrastructure automation. Its four principles are: **Declarative** configuration, **Versioned & Immutable** storage in Git, **Automated Pull** by in-cluster agents, and **Continuous Reconciliation** of drift.

2. **Push-based CI/CD vs. pull-based GitOps—why is pull-based safer for Kubernetes clusters?**  
   In push-based CI/CD, external CI servers hold cluster-admin credentials to run `kubectl apply`. In pull-based GitOps, ArgoCD runs inside the cluster and pulls changes from Git, so cluster credentials never leave the cluster boundary.

3. **How does ArgoCD detect and resolve configuration drift?**  
   ArgoCD periodically compares the desired manifests in Git with the live state in Kubernetes. If a mismatch occurs, it marks the application `OutOfSync` and—when `selfHeal: true` is enabled—automatically re-applies the Git state.

4. **What is the difference between `prune: true` and `selfHeal: true` in an ArgoCD sync policy?**  
   `prune: true` deletes resources from the cluster when their YAML files are removed from Git, whereas `selfHeal: true` reverts manual cluster edits back to the Git state.

5. **When should you choose Helm over Kustomize, and when should you choose Kustomize over Helm?**  
   Choose **Helm** for packaging reusable software or installing third-party tools. Choose **Kustomize** for customizing internal application manifests across environments without template complexity.

6. **Why do teams separate the application source repository from the GitOps manifest repository?**  
   Separating them prevents infinite CI build loops on manifest commits, enforces stricter access controls, and keeps application code commits separate from deployment audit history.

7. **How do you safely promote a release from `dev` to `staging` to `prod` in a GitOps workflow?**  
   Once an image tag is verified in `dev`, a Pull Request updates the image tag in `overlays/prod/kustomization.yaml`. After peer review and merge, ArgoCD automatically syncs `prod`.

8. **Compare rolling, blue/green, and canary deployment strategies.**  
   **Rolling Update** replaces pods gradually with zero downtime; **Blue/Green** runs two full environments and switches traffic instantly via Service/Ingress; **Canary** shifts a small percentage of traffic (e.g., 5–10%) to the new release first to minimize blast radius.

---

## Cleanup & Safety Note
* Temporary `demo-chart/` folder deleted locally after Helm validation.
* Local `kind` cluster and Docker service stopped after offline validation.
* Zero AWS EKS resources or cloud billing incurred.
* No plain-text secrets, tokens, or credentials committed to Git.
