# DevOps Winter Arc — Day 61: Observability & Prometheus Fundamentals

**Assignment:** Metrics Collection, Scraping & PromQL  
**Environment:** Local Docker Compose Stack (Prometheus `v2.54.1` & Node Exporter `v1.8.2`)

---

## 📋 Table of Contents
1. [Objective & Overview](#1-objective--overview)
2. [Core Observability & Prometheus Concepts](#2-core-observability--prometheus-concepts)
3. [Project Architecture & Directory Structure](#3-project-architecture--directory-structure)
4. [Configuration Files](#4-configuration-files)
5. [Step-by-Step Execution & Verification](#5-step-by-step-execution--verification)
6. [PromQL Exercises & Visual Outputs](#6-promql-exercises--visual-outputs)
7. [Failure Testing (Target Down Simulation)](#7-failure-testing-target-down-simulation)
8. [Submission Checklist Answers](#8-submission-checklist-answers)
9. [DevOps Interview Questions & Answers](#9-devops-interview-questions--answers)
10. [Cleanup & Production Security Best Practices](#10-cleanup--production-security-best-practices)

---

## 1. Objective & Overview

The objective of this lab is to understand the foundational principles of **Observability**, deploy a local **Prometheus** and **Node Exporter** monitoring stack using **Docker Compose**, inspect HTTP scrape targets, execute **PromQL** queries to evaluate system health, and simulate a service outage to observe real-time target state transitions. 

Everything runs locally inside isolated Docker containers with zero cloud infrastructure dependencies or costs.

---

## 2. Core Observability & Prometheus Concepts

### Monitoring vs. Observability & The Three Pillars
* **Monitoring:** The process of collecting, aggregating, and analyzing predefined metrics to track system health and trigger alerts when known thresholds are breached (answering *"Is the system working?"*).
* **Observability:** A property of a system that allows engineers to understand its internal state and debug novel, unknown issues purely from its external outputs (answering *"Why is the system behaving this way?"*).
* **The Three Pillars of Observability:**
  1. **Metrics:** Numerical measurements aggregated over time (e.g., CPU utilization, memory usage, HTTP request rates).
  2. **Logs:** Timestamped, immutable records of discrete events emitted by applications and infrastructure.
  3. **Traces:** End-to-end records tracking a single request's journey across distributed microservices.

### Prometheus Architecture & Data Model
* **Pull-Based HTTP Scraping:** Prometheus actively pulls (scrapes) metrics over HTTP from configured endpoints (typically `/metrics`) at regular intervals defined by `scrape_interval`.
* **Exporters:** Helper services (like `node_exporter`) that collect OS, hardware, or third-party application statistics and translate them into Prometheus's plain-text exposition format.
* **Time Series Database (TSDB):** Prometheus stores all scraped data locally in an efficient custom TSDB optimized for high-volume time-series writes and fast range queries.
* **Time Series Data Model:** Every time series is uniquely identified by a **metric name** and a set of **key-value labels**, storing sequential data points consisting of a **millisecond timestamp** and a **64-bit floating-point (`float64`) sample value**:
  $$\text{<metric\_name>\{\text{label1}=\text{"value1"}, \text{label2}=\text{"value2"}\} @ timestamp} \rightarrow \text{float64}$$

### Core Metric Types
| Metric Type | Behavior | Common Example & Query Function |
| :--- | :--- | :--- |
| **Counter** | Monotonically increasing cumulative value (resets to `0` only on process restart). | `http_requests_total` — Always query using `rate()` or `increase()`. |
| **Gauge** | Snapshot value that can arbitrarily go up or down over time. | `node_memory_MemAvailable_bytes`, active connections, queue depth. |
| **Histogram** | Samples observations (e.g., latencies) and counts them into configurable cumulative buckets (`_bucket`, `_sum`, `_count`). | `http_request_duration_seconds_bucket` — Query quantiles via `histogram_quantile(0.95, ...)`. |
| **Summary** | Calculates streaming quantiles (e.g., p50, p95, p99) directly on the client side over a sliding time window. | Request latency quantiles (cannot be mathematically aggregated across multiple instances). |

### The Four Golden Signals (Google SRE)
1. **Latency:** The time taken to service a request (distinguishing between successful and failed requests).
2. **Traffic:** A measure of how much demand is being placed on the system (e.g., HTTP requests per second).
3. **Errors:** The rate of requests that fail, either explicitly (HTTP 500s) or implicitly (wrong content/slow responses).
4. **Saturation:** How "full" a service or resource is, measuring constrained resources like CPU, memory, disk I/O, or queue depth.

---

## 3. Project Architecture & Directory Structure

```text
Day-61-prometheus-metrics/
├── docker-compose.yml
├── prometheus.yml
├── README.md
└── screenshots/
    ├── 01-prometheus-targets-up.png
    ├── 02-query1-up.png
    ├── 03-query2-request-rate.png
    ├── 04-query3-available-memory.png
    ├── 05-query4-cpu-idle.png
    └── 06-failure-test-down.png
```

---

## 4. Configuration Files

### `prometheus.yml`
Defines global scrape/evaluation intervals and configures static targets for self-monitoring (`prometheus`) and host-level metrics (`node_exporter`).

```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  - job_name: "node_exporter"
    static_configs:
      - targets: ["node-exporter:9100"]
```

### `docker-compose.yml`
Deploys the Prometheus server and Node Exporter containers on a shared Docker bridge network.

```yaml
services:
  prometheus:
    image: prom/prometheus:v2.54.1
    container_name: day61-prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
    command:
      - "--config.file=/etc/prometheus/prometheus.yml"

  node-exporter:
    image: prom/node-exporter:v1.8.2
    container_name: day61-node-exporter
    ports:
      - "9100:9100"
```

---

## 5. Step-by-Step Execution & Verification

1. **Start the Stack:**
   ```bash
   docker compose up -d
   docker compose ps
   ```
2. **Inspect Raw Metrics Exposition Endpoint:**
   Navigated to `http://localhost:9100/metrics` to confirm `node-exporter` exposes system metrics in Prometheus text format.
3. **Verify Scrape Targets:**
   Opened `http://localhost:9090/targets` and verified that both `prometheus` and `node_exporter` jobs transitioned to `State: UP`.

![Prometheus Targets UP](screenshots/01-prometheus-targets-up.png)

---

## 6. PromQL Exercises & Visual Outputs

Executed PromQL queries in the Prometheus Graph UI (`http://localhost:9090/graph`) to inspect instant vectors, range vectors, rate calculations, and aggregations.

### Query 1: Target Availability Check (`1 = UP`, `0 = DOWN`)
```promql
up
```
* **Explanation:** Returns an instant vector showing the health status of every scraped target (`1` confirms both targets are reachable and healthy).

![PromQL Query 1 - up](screenshots/02-query1-up.png)

### Query 2: Per-Second HTTP Request Rate (5-Minute Window)
```promql
rate(promhttp_metric_handler_requests_total[5m])
```
* **Explanation:** Computes the per-second average rate of HTTP requests handled by Prometheus's `/metrics` endpoint over the last 5 minutes, automatically handling counter resets.

![PromQL Query 2 - Request Rate](screenshots/03-query2-request-rate.png)

### Query 3: Available System Memory in Megabytes (MB)
```promql
node_memory_MemAvailable_bytes / 1024 / 1024
```
* **Explanation:** Converts the raw `node_memory_MemAvailable_bytes` Gauge metric from bytes into megabytes (`MiB`) for human-readable capacity monitoring.

![PromQL Query 3 - Available Memory](screenshots/04-query3-available-memory.png)

### Query 4: CPU Idle Percentage per Core (1-Minute Window)
```promql
100 * avg by (cpu) (rate(node_cpu_seconds_total{mode="idle"}[1m]))
```
* **Explanation:** Filters CPU time spent in `idle` mode, calculates the per-second rate over 1 minute, aggregates by `cpu` core, and multiplies by `100` to express idle capacity as a percentage.

![PromQL Query 4 - CPU Idle Percentage](screenshots/05-query4-cpu-idle.png)

### Query 5: Count of Scraped Time Series per Job
```promql
count by (job) ({__name__=~".+"})
```
* **Explanation:** Matches all active time series using a regex label matcher on `__name__` and counts the total cardinality grouped by `job`.

---

## 7. Failure Testing (Target Down Simulation)

To validate Prometheus's failure detection during an outage:

1. **Stopped the Node Exporter container:**
   ```bash
   docker compose stop node-exporter
   ```
2. **Waited 20 seconds** (exceeding the 15s `scrape_interval`) and executed `up` in the Prometheus UI. Prometheus immediately marked `job="node_exporter"` as `0` (`DOWN`) while `job="prometheus"` remained `1` (`UP`).

![Failure Test - Node Exporter DOWN](screenshots/06-failure-test-down.png)

3. **Recovered the service:**
   ```bash
   docker compose start node-exporter
   ```
   After the next scrape interval, `node_exporter` returned to `1` (`UP`).

---

## 8. Submission Checklist Answers

### 1. Difference Between Counter, Gauge, and Histogram (with Real-World Examples)
* **Counter:** A cumulative metric that only increases over time and resets to zero only when the monitored process restarts.
  * *Real-World Example:* Total number of completed API requests (`http_requests_total`) or total bytes transmitted over a network interface.
* **Gauge:** A metric representing a single numerical value that can arbitrarily increase or decrease at any moment.
  * *Real-World Example:* Available RAM (`node_memory_MemAvailable_bytes`), current CPU temperature, or active database connections.
* **Histogram:** A metric that samples observations (such as request durations or response sizes) and counts them into predefined cumulative buckets, also tracking the total sum and count of observations.
  * *Real-World Example:* Tracking API response latency (`http_request_duration_seconds_bucket`) to compute 95th or 99th percentile latencies across an entire microservice cluster.

### 2. Why High-Cardinality Labels Harm Prometheus Performance
In Prometheus, **cardinality** refers to the total number of unique time series stored in the database. Every unique combination of a metric name and its label key-value pairs creates a brand-new time series in memory and on disk.

If developers attach unbounded, high-cardinality values as labels—such as `user_id`, `request_id`, `session_token`, or raw client `IP addresses`—millions of distinct time series are generated rapidly. This causes:
* **Memory (RAM) Exhaustion & OOM Kills:** Prometheus holds active time series metadata and chunks in memory; unbounded series creation quickly triggers Out-Of-Memory crashes.
* **TSDB Storage Bloat & Index Slowdowns:** The inverted index grows massively, severely degrading PromQL query performance and disk I/O efficiency.

---

## 9. DevOps Interview Questions & Answers

### Q1. What is the difference between monitoring and observability, and what are the three pillars?
* **Monitoring** tracks known failure modes using predefined dashboards and threshold alerts (e.g., *"Alert when CPU > 85%"*).
* **Observability** enables deep exploration of unknown failure modes in complex distributed systems by correlating telemetry data without deploying new instrumentation code.
* **Three Pillars:** **Metrics** (aggregatable numeric data), **Logs** (discrete event records), and **Traces** (distributed request lifecycle paths).

### Q2. Why does Prometheus use a pull-based scraping model instead of push? When would you use a Pushgateway?
* **Advantages of Pull Model:**
  * Prometheus centrally controls scrape intervals and target discovery.
  * Target health is trivial to detect (`up == 0` when an endpoint fails to respond).
  * Prevents targets from overwhelming the monitoring server during traffic spikes (built-in backpressure).
  * Anyone can inspect raw metrics directly via `curl` or a browser (`http://target:port/metrics`).
* **When to use Pushgateway:** Only for **short-lived batch jobs or cron jobs** whose execution finishes before Prometheus's scheduled scrape interval can reach them.

### Q3. What is the difference between a Counter and a Gauge, and why should you wrap Counters in `rate()`?
* A **Counter** only increases (monotonically), whereas a **Gauge** fluctuates up and down.
* Raw Counter values are cumulative totals since process startup (e.g., `4,500,210` requests), which provide little insight into current traffic. Wrapping a Counter in `rate()` calculates the **per-second rate of increase** over a specified time window and automatically compensates for counter resets caused by container/service restarts.

### Q4. Histogram vs. Summary — why are Histograms preferred for calculating p95/p99 latency across multiple Pods?
* **Summaries** calculate quantiles on the client side before scraping. Because mathematical percentiles cannot be averaged or summed across multiple instances, you cannot compute an accurate global p95 latency across 10 Kubernetes Pods from a Summary.
* **Histograms** store cumulative request counts in standardized buckets (`le="0.1"`, `le="0.5"`, etc.). Prometheus can sum these buckets across all Pods (`sum by (le) (rate(...))`) and then apply `histogram_quantile(0.95, ...)` to compute an accurate cluster-wide p95/p99 latency.

### Q5. What are the Four Golden Signals, and which metrics would you monitor first for a new web service?
* **Four Golden Signals:** **Latency**, **Traffic**, **Errors**, and **Saturation**.
* **First Metrics for a New Web Service:**
  1. **Traffic:** HTTP request rate per second (`rate(http_requests_total[5m])`).
  2. **Errors:** Rate of HTTP `5xx` responses (`rate(http_requests_total{status=~"5.."}[5m])`).
  3. **Latency:** p95/p99 response duration (`histogram_quantile(0.95, sum by (le) (rate(http_request_duration_seconds_bucket[5m])))`).
  4. **Saturation:** Container CPU throttling and memory usage relative to configured limits.

### Q6. What is metric cardinality, and what happens if a developer adds `user_id` as a label?
* **Metric cardinality** is the count of unique time series generated by the cross-product of a metric name and its label values.
* Adding `user_id` creates a separate time series for every single user per metric. With 1 million users and 10 metrics, Prometheus must index and store **10 million time series**, leading to severe memory spikes, sluggish queries, TSDB compaction failures, and eventual OOM crashes. High-cardinality identifiers belong in **logs** or **traces**, never in Prometheus metric labels.

### Q7. How does Prometheus discover targets dynamically in Kubernetes compared to `static_configs`?
* `static_configs` requires manually hardcoding IP addresses or DNS names in `prometheus.yml`, which breaks in dynamic container environments where Pods constantly scale up, terminate, and receive new IPs.
* In Kubernetes, Prometheus uses **`kubernetes_sd_configs` (Kubernetes Service Discovery)** to query the Kubernetes API server directly. It automatically discovers Pods, Services, Endpoints, and Nodes in real time and uses **`relabel_configs`** (often driven by annotations like `prometheus.io/scrape: "true"`) to decide which targets to scrape and how to label them.

---

## 10. Cleanup & Production Security Best Practices

* **Local Stack Cleanup:**
  ```bash
  docker compose down -v
  ```
  All containers and anonymous volumes were cleanly stopped and removed after verification.
* **Production Security Note:** Never expose Prometheus (`:9090`) or Node Exporter (`:9100`) ports directly to the public internet. In production environments, restrict access using private VPC subnets, firewall security groups, TLS encryption, and reverse-proxy authentication (e.g., Nginx/OAuth2 Proxy).
