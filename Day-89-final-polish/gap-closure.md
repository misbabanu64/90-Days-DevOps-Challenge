cat << 'EOF' > Day-89-final-polish/gap-closure.md
# Day 89 — Targeted Weak-Spot Closure (3-Pass Fix)

## 1. Kubernetes DNS Debugging
- **Pass 1 (Write):** Inside Kubernetes, CoreDNS translates Service names (like `backend.default.svc.cluster.local`) into cluster IP addresses so pods can talk to each other. If a pod cannot reach a service by name, the issue is usually a wrong Service selector, a stopped CoreDNS pod, or a NetworkPolicy blocking UDP/TCP port 53. Checking DNS resolution from inside a temporary pod quickly isolates whether the problem is DNS or the app itself.
- **Pass 2 (Command / Architecture):**
  - `kubectl get pods -n kube-system -l k8s-app=kube-dns`
  - `kubectl get svc,endpoints -n <namespace>`
  - `kubectl run dns-test --rm -it --image=busybox -- nslookup <service-name>`
- **Pass 3 (Speak):** Rehearsed out loud in under 60 seconds without notes.

---

## 2. Terraform moved Blocks
- **Pass 1 (Write):** A `moved` block tells Terraform that a resource was renamed or shifted into a module without destroying and recreating the real infrastructure. Instead of deleting a live server or database just because its HCL code name changed, Terraform updates its state mapping safely during the next plan and apply.
- **Pass 2 (Command / Architecture):**
  - Add block: `moved { from = aws_instance.web  to = module.web.aws_instance.main }`
  - Run: `terraform plan`
  - Run: `terraform apply`
- **Pass 3 (Speak):** Rehearsed out loud in under 60 seconds without notes.

---

## 3. AWS NAT Gateway Cost Optimization
- **Pass 1 (Write):** A NAT Gateway lets private subnet resources reach the internet securely, but AWS charges both an hourly fee and a per-GB data processing fee. Heavy S3 or DynamoDB traffic going through a NAT Gateway can create surprise bills. Using free VPC Gateway Endpoints for S3 and DynamoDB routes that traffic directly inside AWS without paying NAT data charges.
- **Pass 2 (Command / Architecture):**
  - `aws ec2 describe-nat-gateways --query 'NatGateways[*].[NatGatewayId,State,SubnetId]'`
  - `aws ec2 describe-vpc-endpoints --query 'VpcEndpoints[*].[VpcEndpointId,ServiceName,State]'`
- **Pass 3 (Speak):** Rehearsed out loud in under 60 seconds without notes.
EOF
ls -lh Day-89-final-polish/gap-closure.md
