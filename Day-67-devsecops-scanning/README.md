# 🛡️ Day 67: DevSecOps — Secret Scanning & Container Vulnerability Scanning

This project demonstrates **Shift-Left Security** in a DevSecOps workflow by detecting hardcoded secrets in Git history using **Gitleaks**, scanning Dockerfiles for security misconfigurations, identifying OS/package vulnerabilities (CVEs) in container images, hardening the Docker image, and generating a Software Bill of Materials (SBOM) using **Trivy**.

---

## 📋 Table of Contents
1. [Lab Objectives](#-lab-objectives)
2. [Tools & Technologies Used](#-tools--technologies-used)
3. [Project Structure](#-project-structure)
4. [Step-by-Step Execution & Findings](#-step-by-step-execution--findings)
   - [Step 1: Secret Scanning with Gitleaks](#step-1-secret-scanning-with-gitleaks)
   - [Step 2: Baseline Dockerfile Misconfiguration Scan](#step-2-baseline-dockerfile-misconfiguration-scan)
   - [Step 3: Baseline Container Image Vulnerability Scan (`v1`)](#step-3-baseline-container-image-vulnerability-scan-v1)
   - [Step 4: Container Hardening (`v2`)](#step-4-container-hardening-v2)
   - [Step 5: Re-Scanning Hardened Dockerfile & Image (`v2`)](#step-5-re-scanning-hardened-dockerfile--image-v2)
   - [Step 6: SBOM Generation & Safe Cleanup](#step-6-sbom-generation--safe-cleanup)
5. [Baseline (`v1`) vs Hardened (`v2`) Comparison](#-baseline-v1-vs-hardened-v2-comparison)
6. [DevSecOps Reflection & Theoretical Questions](#-devsecops-reflection--theoretical-questions)

---

## 🎯 Lab Objectives
* Detect accidental credential/secret leaks across Git commit history before code reaches remote repositories.
* Identify Dockerfile security anti-patterns (running as `root`, missing `HEALTHCHECK`, unpinned/bloated base images).
* Scan container images for `HIGH` and `CRITICAL` Common Vulnerabilities and Exposures (CVEs) using CI/CD quality gates (`--exit-code 1`).
* Remediate findings by migrating to a minimal, unprivileged Alpine-based image and enforcing least-privilege execution.
* Generate an SPDX-compliant SBOM (`sbom.json`) for supply-chain visibility and rapid zero-day impact analysis.

---

## 🛠️ Tools & Technologies Used
* **Gitleaks (`zricethezav/gitleaks:latest`)**: Fast, regex- and entropy-based secret scanner for Git repositories.
* **Trivy (`aquasec/trivy:latest`)**: Comprehensive security scanner for Infrastructure-as-Code (Dockerfiles), container vulnerabilities, and SBOM generation.
* **Docker**: Container runtime used to build baseline (`nginx:1.21`) and hardened (`nginxinc/nginx-unprivileged:1.27-alpine`) images.

---

## 📁 Project Structure
```text
Day-67-devsecops-scanning/
├── Dockerfile                          # Hardened production Dockerfile (non-root, Alpine, HEALTHCHECK)
├── index.html                          # Sample static web application
├── sbom.json                           # SPDX JSON Software Bill of Materials for v2 image
├── README.md                           # Lab documentation and security findings
└── screenshots/                        # Proof of execution & verification screenshots
    ├── 01-gitleaks-secret-detection.png
    ├── 02-trivy-config-baseline.png
    ├── 03-trivy-image-v1-baseline.png
    ├── 04-hardened-dockerfile.png
    ├── 05-trivy-config-hardened.png
    ├── 06-trivy-image-v2-hardened.png
    └── 07-trivy-sbom-generated.png
```

---

## 🚀 Step-by-Step Execution & Findings

### Step 1: Secret Scanning with Gitleaks
Created a temporary local Git repository with a dummy AWS Access Key (`AKIAIOSFODNN7ABCDEFG`) inside `config.env` to simulate an accidental credential commit, then scanned the commit history using Gitleaks:

```bash
docker run --rm -v "$(pwd):/repo" zricethezav/gitleaks:latest detect --source=/repo -v
```

* **Finding:** Gitleaks scanned the commit history and flagged **1 leak** (`aws-access-token` rule triggered on `config.env`).
* **Proof:** ![Gitleaks Secret Detection](./screenshots/01-gitleaks-secret-detection.png)

---

### Step 2: Baseline Dockerfile Misconfiguration Scan
Evaluated an initial baseline `Dockerfile` built on `nginx:1.21` without explicit user privileges or health checks:

```bash
docker run --rm -v "$(pwd):/repo" aquasec/trivy:latest config /repo
```

* **Findings:** Trivy flagged security misconfigurations:
  * **HIGH (`DS002`)**: Container runs as `root` user by default (`USER` directive missing).
  * **LOW (`DS026`)**: Missing `HEALTHCHECK` instruction in the Dockerfile.
* **Proof:** ![Trivy Config Baseline](./screenshots/02-trivy-config-baseline.png)

---

### Step 3: Baseline Container Image Vulnerability Scan (`v1`)
Built `day67-demo:v1` (`nginx:1.21`, Debian-based) and ran Trivy with `--exit-code 1` to simulate a CI/CD security gate:

```bash
docker build -t day67-demo:v1 .
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy-cache:/root/.cache/ \
  aquasec/trivy:latest image --skip-db-update --skip-java-db-update --scanners vuln \
  --severity HIGH,CRITICAL --exit-code 1 day67-demo:v1
```

* **Findings:** The scan exited with **code 1 (Failed)** due to a large attack surface in the outdated Debian base image, uncovering numerous `HIGH` and `CRITICAL` CVEs (e.g., in `zlib1g`, `util-linux`, `libc`, etc.).
* **Proof:** ![Trivy Image v1 Baseline](./screenshots/03-trivy-image-v1-baseline.png)

---

### Step 4: Container Hardening (`v2`)
Remediated both configuration and OS-level risks by updating the `Dockerfile` to use an official unprivileged Alpine base image, running explicitly as non-root (`USER 101`), exposing unprivileged port `8080`, and adding a `HEALTHCHECK`:

```dockerfile
FROM nginxinc/nginx-unprivileged:1.27-alpine
COPY index.html /usr/share/nginx/html/index.html
USER 101
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s CMD wget -q --spider http://localhost:8080/ || exit 1
```

* **Proof:** ![Hardened Dockerfile](./screenshots/04-hardened-dockerfile.png)

---

### Step 5: Re-Scanning Hardened Dockerfile & Image (`v2`)
Built `day67-demo:v2` and re-ran both Trivy configuration and vulnerability scans:

```bash
# 1. Dockerfile Misconfiguration Check
docker run --rm -v "$(pwd):/repo" aquasec/trivy:latest config /repo

# 2. Container Image CVE Scan
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy-cache:/root/.cache/ \
  aquasec/trivy:latest image --skip-db-update --skip-java-db-update --scanners vuln \
  --severity HIGH,CRITICAL day67-demo:v2
```

* **Results:**
  * **Dockerfile Misconfigurations:** Reduced to **`0`** (`Clean - no security findings detected`).
  * **Container Vulnerabilities:** Reduced significantly to **78 total (`HIGH: 75, CRITICAL: 3`)** by switching from an outdated Debian image (`nginx:1.21`) to a lightweight `alpine 3.21.3` unprivileged image.
* **Proof (Config):** ![Trivy Config Hardened](./screenshots/05-trivy-config-hardened.png)
* **Proof (Image):** ![Trivy Image v2 Hardened](./screenshots/06-trivy-image-v2-hardened.png)

---

### Step 6: SBOM Generation & Safe Cleanup
1. **SBOM Generation:** Exported a full SPDX JSON Software Bill of Materials (`sbom.json`, ~177 KB) for `day67-demo:v2`:
   ```bash
   docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy-cache:/root/.cache/ \
     -v "$(pwd):/out" aquasec/trivy:latest image --skip-db-update --skip-java-db-update \
     --format spdx-json -o /out/sbom.json day67-demo:v2
   ```
   * **Proof:** ![Trivy SBOM Generated](./screenshots/07-trivy-sbom-generated.png)

2. **Safe Cleanup:** Removed the temporary `.git` history, dummy `config.env` file, and local demo Docker images (`day67-demo:v1` and `day67-demo:v2`) so no test secrets or unused artifacts remain in the repository or local system.

---

## 📊 Baseline (`v1`) vs Hardened (`v2`) Comparison

| Security Metric | Baseline (`day67-demo:v1`) | Hardened (`day67-demo:v2`) | Improvement |
| :--- | :--- | :--- | :--- |
| **Base Image** | `nginx:1.21` (Debian-based) | `nginxinc/nginx-unprivileged:1.27-alpine` | Minimal attack surface |
| **Container User** | `root` (UID 0) | `nginx` (`USER 101`, non-root) | Least privilege enforced |
| **Listening Port** | `80` (Privileged) | `8080` (Unprivileged) | No root capabilities required |
| **Health Check** | Missing (`DS026` failure) | Configured (`HEALTHCHECK` via `wget`) | Self-healing orchestration support |
| **Dockerfile Misconfigs** | Multiple (`HIGH` & `LOW`) | **0 Misconfigurations** | **100% remediated** |
| **SBOM Artifact** | None | `sbom.json` (SPDX format) | Full dependency visibility |

---

## 💡 DevSecOps Reflection & Theoretical Questions

### 1. What does `--exit-code 1` do in a CI/CD pipeline, and why do severity thresholds matter?
* **`--exit-code 1`** instructs Trivy to return a non-zero exit status whenever vulnerabilities matching the specified criteria are detected. In CI/CD tools (like GitHub Actions, GitLab CI, or Jenkins), a non-zero exit code automatically fails the build step and acts as a **security gate**, preventing vulnerable images from being pushed to a registry or deployed to production.
* **Severity thresholds** (such as `--severity HIGH,CRITICAL`) are crucial to avoid **alert fatigue** and developer friction. Blocking builds over hundreds of `LOW` or `NEGLIGIBLE` informational CVEs (many of which have no available patch or are non-exploitable in context) stalls delivery, whereas gating on `HIGH` and `CRITICAL` issues focuses remediation on severe, actively exploitable risks.

### 2. What is an SBOM, and how does it help during a zero-day vulnerability disclosure (e.g., Log4Shell)?
* An **SBOM (Software Bill of Materials)** is a structured, machine-readable inventory (in standards like **SPDX** or **CycloneDX**) that lists every OS package, library, framework, and dependency version bundled inside a software artifact or container image.
* During a widespread zero-day disclosure like **Log4Shell (`CVE-2021-44228`)**, security and DevOps teams do not need to waste hours rebuilding or re-scanning every microservice from scratch. Instead, they can immediately query their centralized SBOM repository to pinpoint within seconds which running containers include the affected `log4j-core` version and prioritize patching.

### 3. Why is deleting a secret in a new Git commit not enough to secure a leaked credential?
* Git is an immutable, append-only version control system that retains the complete history of every file change. Deleting a secret file (`git rm config.env`) and creating a new commit only removes the credential from the latest `HEAD` snapshot—the plaintext secret remains permanently accessible in earlier commits via `git log -p`, `git show`, or repository forks.
* To properly remediate a leaked secret:
  1. **Immediately revoke and rotate** the exposed credential at the cloud/service provider.
  2. **Scrub the secret from Git history** using tools like `git filter-repo` or BFG Repo-Cleaner and force-push the rewritten history (while coordinating with all collaborators).
