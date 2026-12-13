# Day 72: Ansible & Configuration Management

## 📌 Overview
This lab demonstrates agentless configuration management using **Ansible** on a local control/managed node (`localhost`). Through an idempotent playbook, Jinja2 templating, runtime variable overrides, and event-driven handlers, this project automates local application workspace setup without requiring cloud infrastructure, SSH keys, or incurring any cost.

---

## 🎯 Objectives
* Understand **Configuration Management vs. Infrastructure Provisioning** (Ansible vs. Terraform vs. Packer).
* Build an agentless local Ansible setup using `ansible_connection=local`.
* Structure core Ansible components: **Inventory** (`inventory.ini`), **Playbooks** (`site.yml`), **Tasks**, **Modules**, **Jinja2 Templates** (`.j2`), and **Handlers**.
* Verify **Idempotency** across repeated playbook executions (`changed=2` on first run vs. `changed=0` on second run).
* Test runtime variable overrides (`-e`) and ad-hoc modules (`ping`, `setup`).

---

## 📂 Project Structure

```text
day72-ansible-basics/
├── inventory.ini                 # Defines target hosts and local connection method
├── site.yml                      # Main idempotent Ansible playbook with tasks & handlers
├── templates/
│   └── app.conf.j2               # Jinja2 template for dynamic configuration rendering
├── screenshots/
│   ├── 01-first-run-changed.png          # First run output (changed=2, handler triggered)
│   ├── 02-second-run-idempotency.png     # Second run output (changed=0, handler skipped)
│   └── 03-staging-override-app-conf.png  # Runtime override (app_env=staging) & rendered app.conf
└── README.md                     # Documentation & submission answers
```

---

## ⚙️ Lab Execution Steps

### 1. Dry-Run Preview (`--check --diff`)
Preview changes safely before modifying the filesystem:
```bash
ansible-playbook -i inventory.ini site.yml --check --diff
```

### 2. First Playbook Execution (`changed=2`)
Run the playbook for the first time to create `output/config` and `output/logs`, render `app.conf`, and trigger the reload handler:
```bash
ansible-playbook -i inventory.ini site.yml
```

### 3. Second Playbook Execution (`changed=0` — Idempotency)
Re-run the exact same playbook immediately to verify that no redundant changes occur and the handler is skipped:
```bash
ansible-playbook -i inventory.ini site.yml
```

### 4. Runtime Variable Override (`app_env=staging`)
Override default variables at runtime and inspect the updated configuration file:
```bash
ansible-playbook -i inventory.ini site.yml -e "app_env=staging app_port=9090"
cat output/config/app.conf
```

### 5. Ad-Hoc Commands & Cleanup
Verify connectivity, inspect system facts, and clean up generated artifacts:
```bash
ansible -i inventory.ini local_servers -m ping
ansible -i inventory.ini local_servers -m setup -a "filter=ansible_os_family"
rm -rf output/
```

---

## 📸 Lab Verification Screenshots

### 1. First Playbook Run (`changed=2` & Handler Triggered)
![First Playbook Run](screenshots/01-first-run-changed.png)

### 2. Second Playbook Run (`changed=0` — Idempotency Proven)
![Second Playbook Run](screenshots/02-second-run-idempotency.png)

### 3. Variable Override (`app_env=staging`) & Rendered `app.conf`
![Staging Override Output](screenshots/03-staging-override-app-conf.png)

---

## 📝 Submission Checklist — Conceptual Explanations

### 1. What is Idempotency, and why do Shell Scripts often fail compared to Ansible Modules?
* **Idempotency** is the property where an operation can be executed multiple times without changing the result beyond the initial application. In Ansible, running a playbook once brings the system to the desired state (`changed > 0`), and running it again makes zero modifications (`changed=0`).
* **Why Shell Scripts Fail:** Standard shell commands (such as `mkdir`, `echo >> file.conf`, or `useradd`) are **imperative**—they blindly execute instructions every time they run. Without complex manual `if/else` state checks, re-running a shell script throws errors (e.g., *"File exists"*) or duplicates configuration lines.
* **Why Ansible Modules Succeed:** Ansible modules (`ansible.builtin.file`, `ansible.builtin.template`, etc.) are **declarative**. Before acting, each module inspects the current state of the target resource and only applies changes if the current state differs from the desired state.

---

### 2. When to use Terraform, Ansible, and Packer together in a Production Workflow?
In modern cloud-native and DevOps architectures, **Packer**, **Terraform**, and **Ansible** complement each other across different stages of the infrastructure lifecycle:

| Tool | Role in Workflow | How It Works |
| :--- | :--- | :--- |
| **Packer** *(Image Baking)* | Builds pre-configured, hardened **immutable machine images** (AMIs / VM images) before deployment. | Runs **Ansible** roles during image build time to install OS packages, runtime dependencies, and security baselines into a golden image. |
| **Terraform** *(Infrastructure Provisioning)* | Provisions and manages core **cloud infrastructure** (VPCs, Subnets, EC2/Auto Scaling Groups, EKS, RDS, IAM). | Launches compute instances using the golden AMI built by Packer and tracks cloud state via `terraform.tfstate`. |
| **Ansible** *(Configuration & App Deployment)* | Handles **dynamic configuration management**, runtime secrets injection, and post-provisioning orchestration. | Connects agentlessly over SSH/WinRM to configure dynamic environment parameters, deploy application releases, and manage rolling service reloads. |

**End-to-End Production Flow:**
1. **Build Time:** `Packer` + `Ansible` create an immutable, security-hardened Golden AMI.
2. **Provision Time:** `Terraform` provisions the AWS networking, databases, and EC2/EKS clusters using that Golden AMI.
3. **Runtime / Day-2 Operations:** `Ansible` applies environment-specific configurations (dev/staging/prod), rotates secrets via Ansible Vault, and orchestrates zero-downtime application updates.

---

## 🔒 Security & Cleanup Notes
* All temporary generated files (`output/`) were removed after verification (`rm -rf output/`).
* Sensitive credentials (API tokens, SSH keys, passwords) should never be committed in plain text; always encrypt them using **Ansible Vault** (`ansible-vault encrypt`).
