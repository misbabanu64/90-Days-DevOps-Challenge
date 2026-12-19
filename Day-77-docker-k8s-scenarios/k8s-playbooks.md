# Day 77 — Kubernetes Live Incident Playbooks

## Scenario A: Pod in CrashLoopBackOff
1. Describe the Pod to check Events and the Last State exit code:
   kubectl describe pod <pod-name> -n <namespace>
   - Exit Code 137 = OOMKilled (container exceeded memory limit).
   - Exit Code 1 = Application error (crash on startup, unhandled exception, or bad config).
2. Check previous container logs:
   kubectl logs <pod-name> -n <namespace> --previous
3. Verify configuration and probes:
   - Check for missing environment variables, ConfigMap, or Secret keys.
   - Check if livenessProbe is too aggressive (low initialDelaySeconds or tight timeout).

## Scenario B: Pod Stuck in Pending
1. Describe the Pod and inspect the FailedScheduling event:
   kubectl describe pod <pod-name> -n <namespace>
2. Check common scheduling blockers:
   - Insufficient resources: CPU/memory requests exceed available node capacity.
   - Unbound PVC: kubectl get pvc -n <namespace>
   - Taints / Tolerations & Node Selectors: confirm Pod tolerates node taints and matches nodeSelector/affinity.
   - Namespace ResourceQuota: kubectl describe resourcequota -n <namespace>

## Scenario C: Service Returns 502 / Connection Refused via Ingress
1. Check Service Endpoints:
   kubectl get endpoints <service-name> -n <namespace>
   - Empty list = label selector mismatch or failing readinessProbe.
2. Verify Service Ports (port vs targetPort):
   kubectl describe svc <service-name> -n <namespace>
3. Verify Ingress Configuration (ingressClassName, host/path rules, TLS secret):
   kubectl describe ingress <ingress-name> -n <namespace>
