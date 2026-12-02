# DevOps Winter Arc — Day 62: Grafana Dashboards & Visualization

## 📋 Overview
In this lab, we extended our local Prometheus monitoring stack with **Grafana**, configured **Prometheus as an auto-provisioned data source** using YAML, built a dynamic multi-panel **System Health Dashboard** utilizing template variables (`$instance`) and thresholds, and exported the dashboard configuration as a JSON file for Git version control.

This entire observability stack runs locally using Docker Compose with zero cloud infrastructure costs.

---

## 🎯 Objectives & Key Concepts Covered
* **Grafana Architecture:** Understanding data sources, dashboards, panels, PromQL queries, and visualizations.
* **Provisioning as Code:** Defining data sources via YAML (`grafana/provisioning/datasources/prometheus.yml`) instead of manual UI configuration.
* **Visualization Types:** Selecting the appropriate panel types (`Stat`, `Time Series`, `Gauge`) based on metric behavior.
* **Dashboard Design Methodologies:** Understanding **RED** (Rate, Errors, Duration) for services and **USE** (Utilization, Saturation, Errors) for infrastructure.
* **Template Variables:** Implementing `$instance` (`label_values(up, instance)`) for dynamic filtering across scraped targets.
* **Thresholds & Value Mappings:** Setting color-coded visual indicators (`UP`/`DOWN` states, warning/critical memory thresholds) for rapid incident diagnosis.
* **Dashboard Versioning:** Exporting the dashboard model to JSON (`dashboard-node-health.json`) for Infrastructure-as-Code (IaC) workflows.

---

## 📁 Project Directory Structure
```text
Day-62-grafana-dashboards/
├── docker-compose.yml
├── prometheus.yml
├── dashboard-node-health.json
├── grafana/
│   └── provisioning/
│       └── datasources/
│           └── prometheus.yml
└── screenshots/
    ├── 01-grafana-dashboard-live-data.png
    └── 02-grafana-instance-variable-filter.PNG
```

---

## 🛠️ Implementation & Configuration Files

### 1. Grafana Data Source Provisioning (`grafana/provisioning/datasources/prometheus.yml`)
Automatically connects Grafana to the Prometheus container upon startup:
```yaml
apiVersion: 1
datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: false
```

### 2. Prometheus Scrape Configuration (`prometheus.yml`)
Configures Prometheus to scrape itself and `node-exporter` every 15 seconds:
```yaml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'node-exporter'
    static_configs:
      - targets: ['node-exporter:9100']
```

### 3. Docker Compose Stack (`docker-compose.yml`)
Deploys Prometheus, Node Exporter, and Grafana locally:
```yaml
services:
  prometheus:
    image: prom/prometheus:v2.54.1
    container_name: day62-prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro

  node-exporter:
    image: prom/node-exporter:v1.8.2
    container_name: day62-node-exporter
    ports:
      - "9100:9100"

  grafana:
    image: grafana/grafana:11.2.2
    container_name: day62-grafana
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=admin
    volumes:
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
```

---

## 📊 Dashboard Configuration (`Local Node Health (Day 62)`)

### Template Variable
* **Variable Name:** `instance`
* **Query Type:** Label values (`label_values(up, instance)`)
* **Resolved Values:** `node-exporter:9100`, `localhost:9090`

### Panels & PromQL Queries
| Panel Title | Visualization | PromQL Query | Configuration & Thresholds |
| :--- | :--- | :--- | :--- |
| **Target Status** | Stat | `up{instance="$instance"}` | Value Mappings: `1` = **UP** (Green), `0` = **DOWN** (Red) |
| **CPU Usage %** | Time Series | `100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle", instance="$instance"}[1m])) * 100)` | Unit: `Percent (0-100)` |
| **Available Memory** | Gauge | `(node_memory_MemAvailable_bytes{instance="$instance"} / node_memory_MemTotal_bytes{instance="$instance"}) * 100` | Unit: `Percent (0-100)`, Warning: `25%`, Critical: `10%` |
| **Prometheus Scrape Rate** | Time Series | `rate(promhttp_metric_handler_requests_total[5m])` | Displays HTTP scrape handler request rate per second |

---

## 📸 Outputs & Verification Screenshots

### 1. Live System Health Dashboard (`node-exporter:9100`)
All four panels populated with live metrics from Node Exporter (`Target Status: UP`, real-time `CPU Usage %`, `Available Memory` gauge at ~49.8%, and `Prometheus Scrape Rate`):

![Grafana Dashboard Live Data](screenshots/01-grafana-dashboard-live-data.png)

### 2. Dynamic Filtering with `$instance` Variable (`localhost:9090`)
Switching the `$instance` dropdown to `localhost:9090` dynamically updates all panels—showing `Target Status: UP` and `Prometheus Scrape Rate` for the Prometheus server while displaying `No data` for host-specific Node Exporter CPU/Memory metrics:

![Grafana Instance Variable Filter](screenshots/02-grafana-instance-variable-filter.PNG)

---

## 📝 Submission Checklist Explanations

### 1. Why should data sources and dashboards be provisioned as code rather than configured manually?
* **Reproducibility & Disaster Recovery:** If a Grafana container, server, or Kubernetes cluster is destroyed or rebuilt, dashboards and data sources are automatically restored without manual UI clicks.
* **Version Control & Auditability:** Storing YAML and JSON configurations in Git enables peer reviews (Pull Requests), change tracking, and instant rollbacks if a broken query is introduced.
* **Consistency Across Environments:** Ensures identical observability setups across development, staging, and production clusters while eliminating human configuration drift.

### 2. Difference between the RED Method and the USE Method
| Methodology | Target Layer | Core Signals | Real-World Example |
| :--- | :--- | :--- | :--- |
| **RED Method** | Request-driven services (Microservices, APIs, Ingress) | **R**ate (requests/sec)<br>**E**rrors (failed requests/sec)<br>**D**uration (latency distribution) | Monitoring a Checkout API: tracking incoming HTTP requests/sec (Rate), HTTP `5xx` failure rate (Errors), and p99 response latency (Duration). |
| **USE Method** | Infrastructure resources (Nodes, CPUs, Memory, Disks) | **U**tilization (% busy)<br>**S**aturation (queue depth/throttling)<br>**E**rrors (hardware/OS errors) | Monitoring a Linux Worker Node: tracking CPU % busy (Utilization), CPU run-queue length (Saturation), and disk I/O or ECC memory errors (Errors). |

---

## 💡 Key Interview Questions & Answers

1. **How does Grafana interact with Prometheus—does Grafana store its own time-series metrics?**
   * Grafana is purely a visualization and querying layer; it does **not** store time-series metric data. When a dashboard loads or refreshes, Grafana sends PromQL queries over HTTP to the Prometheus API, and Prometheus computes and returns the results for Grafana to render.
2. **Why is provisioning as code important in Kubernetes and GitOps environments?**
   * In GitOps (e.g., ArgoCD/Flux), clusters are ephemeral and declarative. ConfigMaps mounted into Grafana pods allow dashboards and data sources to be deployed automatically alongside applications without manual post-deployment steps.
3. **When would you use a Time Series panel versus a Stat or Gauge panel?**
   * **Time Series** is used to analyze historical trends, spikes, and correlations over time (e.g., CPU usage over 1 hour). **Stat** is used for single current status values or counts (e.g., `UP`/`DOWN` or active pods), while **Gauge** is ideal for bounded percentage metrics with clear thresholds (e.g., Memory or Disk usage out of 100%).
4. **How do you prevent slow Grafana dashboards when querying high-volume Prometheus metrics?**
   * Limit high-cardinality labels, avoid wide regex matchers, use appropriate `rate()` intervals, and leverage **Prometheus Recording Rules** to pre-compute expensive queries into new time series so Grafana reads pre-aggregated data instantly.

---

## 🧹 Cleanup & Safety
To stop and remove all containers, networks, and volumes created during this lab:
```bash
docker compose down -v
```
*(Note: Default `admin/admin` credentials were used strictly for local testing and must never be used in production environments.)*
