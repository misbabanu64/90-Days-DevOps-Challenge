# Day 80 — Interview Mode: Observability, Monitoring & Incident Response

**Assignment:** High-Latency Triage, SLO Alerting & Signal Correlation  
**Objective:** Master production observability and SRE incident-response scenarios for technical interviews. Walk through a high-latency/high-CPU outage using metrics, logs, and traces together, redesign noisy alerts into SLO burn-rate rules, and rehearse timed answers out loud.  
**Environment:** Offline scenario-based practice (**zero cloud charges**, no heavy local workloads required).

---

## 📁 Folder Structure

```text
day80-observability-scenarios/
├── latency-triage.md   # 5-step investigation & mitigation script for the Checkout API outage
├── better-alerts.yml   # Redesigned symptom-based Prometheus alerting rules
└── README.md           # Complete reference guide, explanations & interview Q&A
```

---

## 1. Core Observability Revision Checklist

- **Three Pillars & Signal Correlation:**
  - **Metrics (Prometheus):** Tells you *what* is broken (rates, latencies, resource usage).
  - **Logs (Loki):** Tells you *why* it failed (stack traces, exceptions, timeout messages).
  - **Traces (OpenTelemetry / Jaeger / Tempo):** Tells you *where* latency happened across distributed microservices.
  - All three are linked together via a shared **`trace_id`** and consistent labels (`service`, `env`, `pod`).
- **Golden Signals & Methods:**
  - **Four Golden Signals:** Latency, Traffic, Errors, Saturation.
  - **RED Method (for services/APIs):** **R**ate (requests/sec), **E**rrors (failed requests), **D**uration (latency distribution).
  - **USE Method (for nodes/hosts/resources):** **U**tilization, **S**aturation, **E**rrors.
- **Reliability Targets:**
  - **SLI (Service Level Indicator):** A quantitative measure of service performance (e.g., % of requests returning HTTP 2xx within 500 ms).
  - **SLO (Service Level Objective):** The internal target for an SLI over a rolling window (e.g., 99.9% availability over 30 days).
  - **SLA (Service Level Agreement):** The formal business contract with customers (with financial/credit penalties if breached).
  - **Error Budget:** `100% - SLO` (e.g., a 99.9% SLO gives a 0.1% error budget ≈ 43.8 minutes/month).
  - **Multi-Window Burn-Rate Alerting:** Pages engineers only when the error budget is being consumed fast enough to threaten the SLO.
- **Alerting Hygiene (Alertmanager):**
  - **Grouping:** Bundles related alerts into a single notification instead of flooding Slack/PagerDuty.
  - **Routing:** Sends critical pages to on-call and low-priority warnings to Slack/tickets.
  - **Inhibition:** Suppresses downstream symptom alerts when a root-cause alert is already firing (e.g., suppress 20 pod alerts if `NodeNotReady` is firing).
  - **Silences:** Temporarily mutes alerts during planned maintenance.
- **Scaling Pitfalls:**
  - **Cardinality Explosion:** Adding unbounded labels (like `user_id`, `request_id`, or `ip_address`) to Prometheus metrics or Loki labels blows up memory/storage.
  - **Recording Rules:** Pre-compute expensive PromQL queries to keep dashboards and alerts fast.
  - **Sampling:** **Head-based** sampling decides at the start of a request (cheap, may miss rare errors); **Tail-based** sampling decides after the request finishes (captures all slow/error traces, higher memory cost).

---

## 2. How `trace_id` Connects Metrics, Logs, and Traces

During an incident, jumping blindly between dashboards wastes precious minutes. **`trace_id`** (propagated across services via OpenTelemetry context headers) acts as the glue across all three pillars:

1. **Metrics (Prometheus — *What* is broken):** An alert or Grafana dashboard highlights a symptom (e.g., Checkout API p99 latency jumped to 4.2 seconds). Using **exemplars**, a slow metric bucket links directly to a sample `trace_id`.
2. **Traces (Jaeger / Tempo — *Where* it is slow):** Opening that `trace_id` displays the full distributed waterfall across services, pinpointing whether time is spent in app CPU, a downstream microservice, or a slow database query.
3. **Logs (Loki — *Why* it failed):** Every structured log line carries the same `trace_id` and matching labels (`service`, `env`, `pod`). Querying Loki by that exact `trace_id` surfaces the exact exception, retry loop, timeout, or connection-pool error for that specific request.

---

## 3. Mitigation vs. Root-Cause Fix (And Why Mitigation Comes First)

| Aspect | Mitigation | Root-Cause Fix |
| :--- | :--- | :--- |
| **Goal** | Stop the bleeding and restore user SLOs as quickly as possible | Permanently eliminate the underlying defect so it doesn't recur |
| **Examples** | Roll back a deploy, scale replicas (`HPA`), shed non-critical load, kill a runaway query | Fix an N+1 SQL query, patch a memory leak, add a missing DB index, tune retry backoff |
| **Timing** | **Immediate** (first priority during an active outage) | **Post-incident** (after stability and SLOs are restored) |

**Why mitigation comes first:** Real users and revenue are impacted *right now*. Deep profiling or live debugging during an active outage extends downtime and burns Error Budget. Mitigating first restores calm and protects users, giving the team space to perform thorough root-cause analysis and write a blameless postmortem.

---

## 4. Scenario Drill 1 Summary — High Latency & CPU Spike (`latency-triage.md`)

**Prompt:** *"At 2:00 PM, p99 latency on the Checkout API jumps from 180 ms to 4.2 seconds, and customer support reports timeouts. Walk through your exact investigation order from alert to mitigation."*

1. **Check the Golden Signals (Grafana):** Confirm Traffic spikes (flash sale/DDoS/retries), Errors (5xx), Saturation (CPU throttling, DB connections), and whether only p99 or also p50 jumped.
2. **Check Recent Changes:** Inspect ArgoCD sync history, GitHub Actions/CI deploys, config changes, and migrations in the last 30–60 minutes.
3. **Isolate the Hot Layer (Metrics + Traces):** Run `kubectl top pods` and inspect slow OpenTelemetry traces to see if time is spent in Checkout CPU, a downstream service, or a DB query.
4. **Inspect Matching Logs (Loki):** Jump from a slow `trace_id` to Loki logs for connection-pool exhaustion, retries, or lock timeouts.
5. **Mitigate First, Root-Cause Second:** Roll back a bad release, scale replicas (HPA), or shed non-critical load to restore SLOs before deep profiling.

---

## 5. Scenario Drill 2 Summary — Noisy Alerting Fix (`better-alerts.yml`)

- **Why the original `HighPodCPU` alert failed:** It used a short `1m` window with no `for:` duration, firing `critical` pages on harmless garbage-collection spikes or brief traffic waves—causing 40 noisy pages/week (alert fatigue) even when zero users were impacted.
- **How we fixed it:**
  - **Critical (Page):** Alert on user-facing symptoms—5xx error ratio breaching SLO (`> 2%` for `5m`) and p99 latency (`> 500ms` for `5m`).
  - **Warning (No Page / Ticket):** Downgraded sustained pod CPU (`> 70%` for `15m`) to a non-paging warning for capacity planning and HPA review.

---

## 6. Incident Response Quick-Reference

| Incident Pattern | Primary Signal to Check | Fastest Safe Mitigation |
| :--- | :--- | :--- |
| **Sudden 5xx Spike After Deploy** | Grafana RED dashboard + Loki error logs + ArgoCD sync history | Immediate rollback (`git revert` / Argo Rollout abort) |
| **Gradual Memory Leak** | Container working-set memory trend + `OOMKilled` restart count | Restart/scale out temporarily; increase limit short-term; profile app |
| **Slow Downstream Database** | OTel trace waterfall (long DB span) + RDS CPU / active connections | Enable read replica / cache, kill runaway query, add missing index |
| **Alert Storm During Node Failure** | Alertmanager active alerts + `NodeNotReady` root alert | Use Alertmanager grouping + inhibition rules so only root cause pages |

---

## 7. Interview Questions & Ready Answers (Rehearse Out Loud)

### Q1. A production service has normal CPU and memory, yet p99 latency just tripled. What could be causing it, and how do you prove it?
- **Possible causes:** Downstream dependency slowness, slow database query or row lock, exhausted DB/HTTP connection pool, thread-pool starvation, or DNS/network latency.
- **How to prove it:** Check OpenTelemetry/Jaeger traces to find the exact long span in the request waterfall, then jump via `trace_id` to Loki logs to check for timeouts, lock waits, or pool exhaustion.

### Q2. What is the difference between SLI, SLO, and SLA, and how do you use an Error Budget in day-to-day engineering decisions?
- **SLI** is the metric (what you measure), **SLO** is the internal target (what you aim for), and **SLA** is the external contract with penalties (what you promise customers).
- **Error Budget** (`100% - SLO`) balances speed vs. reliability: if budget remains, the team can ship features rapidly; if the budget is exhausted, feature launches pause to focus on reliability, bug fixes, and testing.

### Q3. Why is alerting on high CPU alone considered an anti-pattern compared to alerting on error-budget burn rate?
- High CPU is a *cause*, not a user-facing *symptom*. Short CPU bursts (like GC or auto-scaling lag) don't hurt users, so paging on CPU causes alert fatigue. Alerting on error-budget burn rate pages only when real users are experiencing errors or latency that threaten the SLO.

### Q4. How do you investigate a Kubernetes Pod that keeps restarting every few hours without throwing obvious application errors?
- Run `kubectl describe pod <name>` and check `Last State` / `Reason` (look for `OOMKilled`, exit code `137`, or liveness probe failures).
- Check `kubectl logs --previous <pod>` for the final lines before termination.
- Review container working-set memory trends in Grafana to spot gradual memory leaks, and check `kubectl get events` for node eviction or pressure.

### Q5. What is cardinality explosion in Prometheus and Loki, and how do you prevent a developer from crashing your monitoring stack?
- **Cardinality explosion** happens when metrics or log labels include high-cardinality/unbounded values (like `user_id`, `order_id`, `trace_id`, or raw URLs), creating millions of unique time series/streams and exhausting RAM and disk.
- **Prevention:** Restrict labels to bounded values (`env`, `service`, `status_code`), put IDs inside log bodies instead of labels, enforce label allowlists/relabel configs in Prometheus/Alloy, and set ingestion limits.

### Q6. During a major outage, you get 50 alerts in 2 minutes. How do Alertmanager grouping and inhibition prevent alert storms?
- **Grouping** merges all 50 related alerts (e.g., by `alertname`, `cluster`, or `service`) into a single bundled notification so on-call isn't spammed.
- **Inhibition** suppresses secondary symptom alerts (e.g., high latency or pod unreachable) when a higher-priority root-cause alert (e.g., `NodeNotReady` or database down) is already firing.

### Q7. Walk through how you would instrument a brand-new microservice from scratch using OpenTelemetry.
1. Add the OpenTelemetry SDK and auto-instrumentation for the language/framework (HTTP server/client, DB driver).
2. Configure `OTEL_SERVICE_NAME`, resource attributes (`env`, `version`), and context propagation headers (W3C `traceparent`).
3. Deploy an **OpenTelemetry Collector** to receive, batch, filter, and export signals to **Prometheus** (metrics), **Loki** (logs), and **Jaeger/Tempo** (traces).
4. Inject `trace_id` into structured JSON logs and enable exemplars on Prometheus histograms to link all three pillars.
5. Verify traces, RED metrics, and correlated logs appear in Grafana end-to-end.

---

## 8. Submission Checklist

- [x] `latency-triage.md` outlining the 5-step investigation and mitigation workflow
- [x] `better-alerts.yml` replacing the noisy CPU alert with symptom-based SLO/latency alerts and proper `for:` durations
- [x] Detailed explanation of how `trace_id` connects Prometheus metrics, Loki logs, and Jaeger/Tempo traces
- [x] Detailed explanation of mitigation vs. root-cause fix and why mitigation comes first
- [ ] Rehearse explaining **Project 10 (Monitoring Platform with SLOs)** out loud in under 3 minutes
- [ ] Practice answering all 7 interview questions above out loud

---

> *Correlate the signals. Mitigate first. Learn from every incident.*
