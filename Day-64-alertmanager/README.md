# Day 64: Alertmanager & Alerting Rules — Alert Evaluation, Routing, Grouping & Silencing

## Overview
This project demonstrates how **Prometheus** and **Alertmanager** work together in a local Docker Compose environment to detect service outages, evaluate alerting rules, group and route notifications, and temporarily silence alerts during planned maintenance.

All components run locally in lightweight Docker containers (`prometheus`, `alertmanager`, and `node-exporter`) with zero cloud cost.

---

## Architecture & Separation of Responsibilities

```text
+-------------------+       Scrapes Metrics (/metrics)       +--------------------+
|   Node Exporter   | <------------------------------------- |     Prometheus     |
|   (Port 9100)     |                                        |    (Port 9090)     |
+-------------------+                                        +---------+----------+
                                                                       |
                                                          Evaluates alert-rules.yml
                                                          Sends Firing Alerts (HTTP)
                                                                       |
                                                                       v
                                                             +--------------------+
                                                             |    Alertmanager    |
                                                             |    (Port 9093)     |
                                                             +---------+----------+
                                                                       |
                                                       Deduplicates, Groups, Routes,
                                                            Inhibits & Silences
                                                                       |
                                                                       v
                                                          [ critical-receiver ]
                                                          [ default-receiver  ]
```

* **Prometheus:** Scrapes metrics from targets (`prometheus` and `node-exporter`), evaluates alert expressions (`up == 0`) every `10s`, manages the `for:` timer (`30s`), and forwards firing alerts to Alertmanager.
* **Alertmanager:** Receives firing alerts from Prometheus and handles deduplication, grouping (`group_by`), timing (`group_wait`, `group_interval`, `repeat_interval`), routing based on labels (`severity="critical"`), inhibition, and maintenance silences.

---

## Project Structure

```text
Day-64-alertmanager/
├── alert-rules.yml
├── alertmanager.yml
├── docker-compose.yml
├── prometheus.yml
├── README.md
└── screenshots/
    ├── 01-prometheus-instancedown-firing.png
    ├── 02-alertmanager-grouped-alert.png
    └── 03-alertmanager-active-silence.png
```

---

## Configuration Files

### 1. `alert-rules.yml`
Defines the `InstanceDown` alert rule that triggers when `up == 0` persists for `30s`.
```yaml
groups:
  - name: instance-health
    rules:
      - alert: InstanceDown
        expr: up == 0
        for: 30s
        labels:
          severity: critical
        annotations:
          summary: "Target {{ $labels.instance }} is down"
          description: "Job {{ $labels.job }} on {{ $labels.instance }} has been unreachable for more than 30s."
```

### 2. `alertmanager.yml`
Configures grouping, timing intervals, and label-based routing (`severity="critical"` routed to `critical-receiver`).
```yaml
route:
  receiver: "default-receiver"
  group_by: ["alertname", "job"]
  group_wait: 10s
  group_interval: 30s
  repeat_interval: 1h
  routes:
    - matchers:
        - severity="critical"
      receiver: "critical-receiver"

receivers:
  - name: "default-receiver"
  - name: "critical-receiver"
```

### 3. `prometheus.yml`
Configures scrape intervals, Alertmanager target integration, rule file loading, and scrape jobs.
```yaml
global:
  scrape_interval: 10s
  evaluation_interval: 10s

alerting:
  alertmanagers:
    - static_configs:
        - targets: ["alertmanager:9093"]

rule_files:
  - "/etc/prometheus/alert-rules.yml"

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  - job_name: "node_exporter"
    static_configs:
      - targets: ["node-exporter:9100"]
```

### 4. `docker-compose.yml`
Runs Prometheus, Alertmanager, and Node Exporter locally with read-only mounted configuration files.
```yaml
services:
  prometheus:
    image: prom/prometheus:v2.54.1
    container_name: day64-prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - ./alert-rules.yml:/etc/prometheus/alert-rules.yml:ro

  alertmanager:
    image: prom/alertmanager:v0.27.0
    container_name: day64-alertmanager
    ports:
      - "9093:9093"
    volumes:
      - ./alertmanager.yml:/etc/alertmanager/alertmanager.yml:ro

  node-exporter:
    image: prom/node-exporter:v1.8.2
    container_name: day64-node-exporter
    ports:
      - "9100:9100"
```

---

## Lab Execution Steps

1. **Start the Local Stack:**
   ```bash
   docker compose up -d
   docker compose ps
   ```
   Verified at `http://localhost:9090/alerts` that `InstanceDown` was loaded and in the **Inactive (green)** state.

2. **Simulate a Live Outage:**
   ```bash
   docker compose stop node-exporter
   ```
   Observed the alert lifecycle transition in Prometheus:
   `Inactive (green)` -> `Pending (yellow, during 30s for: duration)` -> `Firing (red)`.

3. **Verify Grouping & Routing in Alertmanager:**
   Opened Alertmanager UI and confirmed `InstanceDown` appeared grouped under `alertname="InstanceDown"` and `job="node_exporter"`, routed to `critical-receiver`.

4. **Create a Maintenance Silence:**
   Created a 10-minute silence rule with the comment `Planned maintenance test` and verified the silence state became **Active**.

5. **Restore Target & Cleanup:**
   ```bash
   docker compose start node-exporter
   docker compose down -v
   ```
   Confirmed the alert auto-resolved once Node Exporter came back online, then cleanly removed all containers and networks.

---

## Lab Verification Screenshots

### 1. Prometheus Alert Evaluation (`InstanceDown` Firing)
![Prometheus InstanceDown Firing](./screenshots/01-prometheus-instancedown-firing.png)

### 2. Alertmanager Grouped & Routed Alert
![Alertmanager Grouped Alert](./screenshots/02-alertmanager-grouped-alert.png)

### 3. Alertmanager Active Maintenance Silence
![Alertmanager Active Silence](./screenshots/03-alertmanager-active-silence.png)

---

## Submission Questions & Explanations

### 1. Difference between `Pending` and `Firing` states & why the `for:` clause prevents flapping alerts
* **Pending:** When an alert expression (`expr`, e.g., `up == 0`) first evaluates to true, Prometheus moves the alert into the `Pending` state and starts counting the `for:` duration (`30s`). No notification is sent to Alertmanager during this phase.
* **Firing:** Once the condition remains continuously true for the entire `for:` duration, the alert transitions to `Firing`, and Prometheus dispatches it to Alertmanager.
* **Preventing Flapping:** In production environments, brief network blips or 2–5 second CPU spikes are common. Without a `for:` clause, transient glitches would repeatedly trigger and resolve alerts (flapping), causing unnecessary noise and alert fatigue. The `for:` duration ensures engineers are only paged for sustained, genuine issues.

### 2. Alertmanager Noise-Reduction Mechanisms
* **Grouping:** Combines multiple related firing alerts (based on `group_by` labels like `alertname` and `job`) into a single consolidated notification instead of flooding on-call engineers with dozens of separate alerts during a single incident.
* **Routing:** Evaluates alert labels against a routing tree (`routes` and `matchers`) to dispatch notifications to the appropriate receiver (e.g., `severity="critical"` to PagerDuty, `severity="warning"` to Slack).
* **Inhibition:** Automatically suppresses lower-severity or downstream alerts when a higher-level root-cause alert is already firing (e.g., suppressing individual Pod alerts when the entire Node is down).
* **Silencing:** Temporarily mutes alerts matching specific label filters for a scheduled time window (e.g., during planned upgrades or maintenance windows).

---

## Key Interview Takeaways

* **Why separate Prometheus and Alertmanager?** Prometheus focuses on time-series scraping and rule evaluation, while Alertmanager specializes in stateful alert deduplication, grouping, routing, and notification delivery. When running multiple Prometheus replicas in High Availability (HA), both send identical alerts to Alertmanager, which deduplicates them so on-call engineers are never paged twice.
* **Timing Parameters:**
  * `group_wait` (`10s`): How long Alertmanager waits to buffer incoming alerts for a new group before sending the initial notification.
  * `group_interval` (`30s`): How long Alertmanager waits before sending updates when new alerts are added to an already-notified group.
  * `repeat_interval` (`1h`): How long Alertmanager waits before re-sending a notification for an unresolved alert.
* **Symptom-Based vs. Cause-Based Alerting:** Alerting on user-facing symptoms (high 5xx error rates, latency SLO burn, service downtime) ensures notifications are actionable, whereas alerting on brief resource spikes (short CPU bursts) leads to alert fatigue.
* **Security Best Practice:** Never commit webhook URLs, SMTP credentials, or PagerDuty keys directly into `alertmanager.yml` in Git; always inject them via secrets management or environment files.
