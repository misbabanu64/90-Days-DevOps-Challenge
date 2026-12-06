# Day 66: SLIs, SLOs, Error Budgets & Burn-Rate Alerting

## Assignment Overview
**Objective:** Define Service Level Indicators (SLIs), Service Level Objectives (SLOs), and Error Budgets, then implement Prometheus recording rules and an error-budget burn-rate alert in a local Docker Compose stack. This lab runs locally with zero AWS resources or cloud charges.

---

## 1. Core SRE Concepts Learned

* **SLI (Service Level Indicator):** A quantitative measure of service quality (e.g., percentage of HTTP requests returning non-5xx responses or completing under 300 ms).
* **SLO (Service Level Objective):** An internal reliability target set for an SLI over a rolling time window (e.g., 99.9% availability over 30 days).
* **SLA (Service Level Agreement):** An external legal or business contract with customers that includes financial or service credit penalties if breached.
* **Error Budget:** The allowable margin of unreliability (`100% - SLO`), used as a shared contract between developers and operations to balance feature velocity against stability work.
* **Burn Rate:** How fast a service consumes its error budget relative to the SLO window. A burn rate of `1` exhausts a 30-day budget in 30 days, whereas a burn rate of `14.4` exhausts it in ~50 hours.
* **Prometheus Recording Rules:** Precomputed PromQL expressions saved as new time series for fast dashboard rendering and reliable alerting.
* **Multi-Window, Multi-Burn-Rate Alerting:** Combining short and long evaluation windows with different burn-rate thresholds to catch both sudden outages and slow degradation.

---

## 2. SLI, SLO, SLA & Error Budget Reference

| Target SLO (30 Days) | Error Budget (%) | Allowed Downtime / 30 Days | Typical Use Case |
| :--- | :--- | :--- | :--- |
| **99.0%** ("two nines") | 1.0% | 7 hours 12 minutes | Internal tools, staging environments |
| **99.9%** ("three nines") | 0.1% | 43 minutes 12 seconds | Standard customer-facing web apps & APIs |
| **99.95%** | 0.05% | 21 minutes 36 seconds | Core e-commerce, checkout, authentication |
| **99.99%** ("four nines") | 0.01% | 4 minutes 19 seconds | Payment rails, critical multi-region platforms |

> **SRE Principle:** Aiming for 100% reliability is almost always the wrong target—each additional "nine" multiplies infrastructure cost and slows down product delivery. Use the error budget as a shared contract between developers and operations.

---

## 3. Repository Structure

```text
Day-66-slo-burn-rate/
├── docker-compose.yml
├── prometheus.yml
├── slo-rules.yml
├── screenshots/
│   ├── 01-graph-sli-error-ratio.png
│   └── 02-alerts-firing.png
└── README.md
```

---

## 4. Configuration Files

### `slo-rules.yml`
```yaml
groups:
  - name: slo-recording-rules
    rules:
      # Error ratio over a 5-minute window (non-2xx requests / total requests)
      - record: job:http_error_ratio:rate5m
        expr: |
          sum(rate(prometheus_http_requests_total{code!~"2.."}[5m]))
          /
          sum(rate(prometheus_http_requests_total[5m]))

      # Availability SLI (percentage of successful 2xx requests)
      - record: job:http_availability_sli:rate5m
        expr: 1 - job:http_error_ratio:rate5m

  - name: slo-burn-rate-alerts
    rules:
      # Target SLO = 99.0% (Error Budget = 1% = 0.01)
      # Alert if error ratio exceeds 5x burn rate (5% errors over 5m)
      - alert: HighErrorBudgetBurnRate
        expr: job:http_error_ratio:rate5m > (5 * 0.01)
        for: 30s
        labels:
          severity: critical
          slo: "99-percent"
        annotations:
          summary: "Fast error budget burn detected"
          description: "Error ratio is {{ $value | humanizePercentage }}, exceeding 5x burn rate for a 99% SLO."
```

### `prometheus.yml`
```yaml
global:
  scrape_interval: 10s
  evaluation_interval: 10s

rule_files:
  - "/etc/prometheus/slo-rules.yml"

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]
```

### `docker-compose.yml`
```yaml
services:
  prometheus:
    image: prom/prometheus:v2.54.1
    container_name: day66-prometheus-slo
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - ./slo-rules.yml:/etc/prometheus/slo-rules.yml:ro
```

---

## 5. Step-by-Step Execution & Verification

1. **Start the Prometheus Stack:**
   ```bash
   docker compose up -d
   docker ps
   ```
2. **Verify Recording & Alerting Rules:**
   Navigated to `http://localhost:9090/rules` and confirmed both `slo-recording-rules` and `slo-burn-rate-alerts` loaded in `OK` state with zero syntax errors.
3. **Simulate Healthy Baseline Traffic:**
   ```bash
   for i in $(seq 1 30); do curl -s -o /dev/null http://localhost:9090/-/healthy; done
   ```
4. **Simulate HTTP Error Spike:**
   Sent failing HTTP requests to trigger non-2xx responses in `prometheus_http_requests_total` and exceed the 5x burn-rate threshold (`> 0.05` error ratio):
   ```bash
   for i in $(seq 1 20); do curl -s -o /dev/null "http://localhost:9090/api/v1/query?query=invalid_syntax(("; done
   ```
5. **Observe Alert Lifecycle & Recovery:**
   * Watched `HighErrorBudgetBurnRate` transition from `Inactive` -> `Pending` (for 30s) -> `Firing` on `http://localhost:9090/alerts`.
   * Verified recovery as healthy requests pushed the rolling 5-minute window back below the 5% error ratio threshold.
6. **Cleanup:**
   ```bash
   docker compose down -v
   ```

---

## 6. Verification Screenshots

### 1. Prometheus Graph — Availability SLI & Error Ratio (`http://localhost:9090/graph`)
![SLI and Error Ratio Graph](screenshots/01-graph-sli-error-ratio.png)

### 2. Prometheus Alerts — `HighErrorBudgetBurnRate` Firing (`http://localhost:9090/alerts`)
![High Error Budget Burn Rate Firing](screenshots/02-alerts-firing.png)

---

## 7. Submission Checklist Answers

### 1. Allowed Monthly Downtime (in minutes) for a 99.5% SLO over 30 Days
* **Total minutes in 30 days:** $30 \times 24 \times 60 = 43,200\text{ minutes}$
* **Error Budget for 99.5% SLO:** $100\% - 99.5\% = 0.5\%$ ($0.005$)
* **Allowed Downtime:** $43,200 \times 0.005 = 216\text{ minutes}$ (3 hours 36 minutes)

### 2. Difference Between SLI, SLO, and SLA (E-Commerce API Example)
* **SLI (Service Level Indicator):** The real-time quantitative measurement of service reliability.
  * *E-Commerce Example:* Percentage of `/checkout` API requests returning HTTP `200` within `300 ms`.
* **SLO (Service Level Objective):** The internal reliability target the engineering team commits to maintaining over a rolling period.
  * *E-Commerce Example:* `99.9%` of `/checkout` requests must succeed over a rolling 30-day window.
* **SLA (Service Level Agreement):** The formal legal agreement with customers defining financial compensation or credits if reliability drops below a guaranteed threshold.
  * *E-Commerce Example:* If monthly checkout availability falls below `99.5%`, merchant partners receive a `10%` invoice credit.

### 3. What is an Error Budget, and What Should a Team Do When It is Exhausted?
* **Error Budget:** The maximum acceptable unreliability ($100\% - \text{SLO}$) over a rolling window. It provides an objective framework to balance rapid feature releases against system reliability.
* **Action When Exhausted:** Freeze non-critical feature deployments and redirect engineering capacity toward reliability improvements—such as fixing root causes, adding automated rollback checks, improving observability, and conducting load/chaos testing—until the rolling error budget recovers.

---

## 8. Interview Questions & Answers

1. **What is the difference between an SLI, an SLO, and an SLA?**
   * **SLI** is what you measure (the metric), **SLO** is the internal target you aim for, and **SLA** is the external contractual promise with legal or financial penalties if breached.
2. **Why should an internal SLO always be stricter than an external SLA?**
   * Having a stricter internal SLO (e.g., 99.9% SLO vs. 99.5% SLA) creates a safety buffer so the engineering team can detect and resolve degradation before violating customer contracts or paying penalties.
3. **What is an Error Budget, and how does it resolve conflict between product velocity and reliability?**
   * Instead of subjective debates between developers wanting fast releases and ops wanting stability, the error budget sets a shared data-driven rule: ship features freely while budget remains, and pause releases to focus on stability once the budget is spent.
4. **Why is 100% reliability usually not a practical engineering goal?**
   * Each extra "nine" of reliability requires exponentially higher infrastructure redundancy and operational effort while slowing down innovation, and users rarely notice the difference between 99.99% and 100% due to their own network/device unreliability.
5. **What is a burn-rate alert, and why is it better than alerting on a static error percentage alone?**
   * A burn-rate alert measures how quickly the error budget is being consumed relative to the SLO window. Unlike static thresholds, it scales automatically with the SLO target, reduces alert fatigue on minor blips, and catches both sudden severe outages and slow persistent leaks.
6. **What are Prometheus recording rules, and why are they used for SLI/SLO calculations?**
   * Recording rules precompute complex or expensive PromQL expressions on a regular interval and store them as new time series. They keep SLI dashboards fast and allow burn-rate alerts to evaluate pre-aggregated ratios reliably.
7. **If a service has a 99.9% availability SLO over 30 days, roughly how many minutes of downtime are allowed?**
   * $43,200\text{ minutes} \times 0.1\%\ (0.001) = 43.2\text{ minutes}$ (43 minutes and 12 seconds).
