# Scenario Drill 1: High Latency & CPU Spike Outage Triage

## Prompt
"At 2:00 PM, p99 latency on the Checkout API jumps from 180 ms to 4.2 seconds, and customer support reports timeouts. Walk through your exact investigation order from alert to mitigation."

---

## 5-Step Investigation & Mitigation Workflow

### 1. Check the Golden Signals (Grafana)
First, open the Grafana dashboard for the Checkout API and check the four Golden Signals:
- **Traffic:** Did requests spike suddenly (e.g., flash sale, retry storm, or DDoS)?
- **Errors:** Are 5xx error rates or timeouts rising alongside latency?
- **Saturation:** Has CPU hit throttling limits, memory approached OOM, or database connection pools maxed out?
- **Latency:** Confirm whether the spike is affecting only p99/p95 (tail latency) or also median (p50) response times.

### 2. Check Recent Changes
Most production outages follow a recent change. Inspect deployments and configuration updates from the last 30–60 minutes:
- **ArgoCD / GitOps:** Check sync history for a new app image tag or Helm value change.
- **CI/CD (GitHub Actions / Jenkins):** Look for recent merges, feature flag flips, or environment variable updates.
- **Infrastructure:** Check if any Terraform changes, network policies, or database migrations ran around 2:00 PM.

### 3. Isolate the Hot Layer (Metrics + Traces)
Narrow down *where* the 4.2 seconds are being spent:
- Run `kubectl top pods` to identify which Checkout pods have high CPU or memory usage.
- Open **OpenTelemetry / Jaeger / Tempo** distributed traces for a slow request (latency > 4s).
- Read the trace waterfall to see whether the delay is inside:
  - Checkout API application CPU/code
  - A downstream microservice call
  - A slow database query or lock wait

### 4. Inspect Matching Logs (Loki)
Jump directly from a slow `trace_id` to **Loki** logs using that exact trace ID and service labels:
- Look for connection-pool exhaustion, upstream timeouts, excessive retry loops, deadlocks, or thread-pool starvation.
- Correlate timestamps with the exact latency jump at 2:00 PM.

### 5. Mitigate First, Root-Cause Second
Restore user traffic and SLOs before doing deep profiling:
- **If caused by a recent deploy:** Roll back immediately (`git revert`, ArgoCD rollback, or abort rollout).
- **If caused by a traffic spike:** Scale replicas up (`HPA` or manual scale) and shed non-critical load/rate-limit if needed.
- **If caused by a slow DB query:** Kill the runaway query or route reads to a replica while keeping the service alive.
- Only *after* latency returns to normal (~180 ms), perform deep root-cause analysis, profiling, and write the postmortem.
