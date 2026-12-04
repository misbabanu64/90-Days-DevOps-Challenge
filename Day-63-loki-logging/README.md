# Day 63: Log Aggregation with Grafana Loki & Promtail

**Assignment:** Centralized Logging, Label Indexing & LogQL  
**Objective:** Deploy a local centralized logging stack using Grafana Loki, Promtail, and Grafana via Docker Compose, ship structured JSON application logs, and query/visualize them using LogQL—running entirely on local containers with zero cloud charges.

---

## 1. Topics Covered & Core Concepts

### Why Centralized Logging Matters in Container & Kubernetes Environments
In ephemeral container and Kubernetes environments, pods and containers are frequently created, scaled, and terminated. Local container logs (`docker logs` or `kubectl logs`) are tied to the lifecycle of individual containers and are lost when a container crashes or is rescheduled. Centralized logging aggregates logs from all services into a persistent, searchable backend so engineers can debug failures, audit events, and correlate incidents across distributed microservices.

### Grafana Loki Architecture
Unlike traditional log search engines that index the full text of every log line, **Grafana Loki** is inspired by Prometheus and **indexes only metadata labels** (such as `job`, `env`, `namespace`, or `service`). The raw log content is compressed into chunks and stored in object storage or local filesystem blocks. This design drastically reduces memory, CPU, and storage overhead while maintaining fast query performance when filtered by labels.

### Log Shippers (Promtail / Grafana Alloy / Fluent Bit)
Log shippers act as agents running alongside applications to collect, transform, and forward logs:
* **Promtail** discovers log targets (local files or Kubernetes pods), tails log files in real time, attaches metadata labels, tracks read offsets in a `positions.yaml` file, and pushes log streams to Loki's HTTP API (`/loki/api/v1/push`).
* **Grafana Alloy** (the modern OpenTelemetry-native successor to Promtail) and **Fluent Bit** perform similar log collection, parsing, and routing roles in production clusters.

### Structured Logging (JSON / logfmt) vs. Unstructured Plain-Text Logs
* **Unstructured Plain-Text Logs:** Free-form strings (e.g., `2026-12-04 ERROR orders database timeout 1250ms`) that require fragile regular expressions to parse.
* **Structured Logs (JSON / logfmt):** Key-value formatted logs (e.g., `{"level":"error","service":"orders","msg":"database timeout","latency_ms":1250}`) that allow LogQL parsers (`| json` or `| logfmt`) to extract fields dynamically at query time for accurate filtering and metric aggregation.

### LogQL Fundamentals
* **Stream Selectors:** Filter log streams using indexed labels: `{job="app-logs", env="dev"}`
* **Line Filters:** Fast substring or regex matching on raw log lines before parsing: `|= "error"` (contains), `!= "debug"` (does not contain), `|~ "timeout|refused"` (regex match).
* **Parsers:** Extract fields from structured log bodies at query time: `| json` or `| logfmt`.
* **Metric Queries:** Transform log streams into time-series metrics using range vector functions like `rate()` and `count_over_time()`.

### Correlating Metrics (Prometheus) with Logs (Loki)
Because Loki shares Prometheus's exact label model and service discovery conventions, teams can inspect a latency or error spike on a Prometheus dashboard in Grafana and pivot directly into **Grafana Explore** with the same labels (`job`, `env`, `service`) to view the exact logs from that time window.

---

## 2. Project Directory Layout

```text
Day-63-loki-logging/
├── docker-compose.yml
├── promtail-config.yml
├── README.md
├── logs/
│   └── app.log
├── grafana/
│   └── provisioning/
│       └── datasources/
│           └── loki.yml
└── screenshots/
    ├── 01-grafana-explore-all-logs.png
    ├── 02-query2-error-filter.png
    ├── 03-query3-json-parser-filter.png
    └── 04-query4-metric-graph.png
```

---

## 3. Configuration Files

### `docker-compose.yml`
Defines the three local services (`loki`, `promtail`, and `grafana`) on a shared Docker bridge network:

```yaml
services:
  loki:
    image: grafana/loki:3.1.1
    container_name: day63-loki
    ports:
      - "3100:3100"
    command: -config.file=/etc/loki/local-config.yaml

  promtail:
    image: grafana/promtail:3.1.1
    container_name: day63-promtail
    volumes:
      - ./promtail-config.yml:/etc/promtail/config.yml:ro
      - ./logs:/var/log/demo:ro
    command: -config.file=/etc/promtail/config.yml

  grafana:
    image: grafana/grafana:11.2.2
    container_name: day63-grafana
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=admin
    volumes:
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
```

### `promtail-config.yml`
Configures Promtail to tail `/var/log/demo/*.log`, attach `job="app-logs"` and `env="dev"` labels, store cursor offsets in `/tmp/positions.yaml`, and push logs to Loki:

```yaml
server:
  http_listen_port: 9080

positions:
  filename: /tmp/positions.yaml

clients:
  - url: http://loki:3100/loki/api/v1/push

scrape_configs:
  - job_name: app-logs
    static_configs:
      - targets:
          - localhost
        labels:
          job: app-logs
          env: dev
          __path__: /var/log/demo/*.log
```

### `grafana/provisioning/datasources/loki.yml`
Automatically provisions Loki as the default datasource in Grafana upon startup:

```yaml
apiVersion: 1

datasources:
  - name: Loki
    type: loki
    access: proxy
    url: http://loki:3100
    isDefault: true
    editable: false
```

---

## 4. Practical Lab Execution & LogQL Queries

### Step 1: Initialize Log File & Launch Stack
```bash
mkdir -p logs grafana/provisioning/datasources
touch logs/app.log
docker compose up -d
```

### Step 2: Emit Structured JSON Application Logs
```bash
echo '{"level": "info", "service": "orders", "msg":"order created", "latency_ms":42}' >> logs/app.log
echo '{"level": "warn", "service": "payments", "msg": "retrying gateway", "latency_ms": 310}' >> logs/app.log
echo '{"level": "error", "service": "orders", "msg":"database timeout", "latency_ms":1250}' >> logs/app.log
echo '{"level": "error", "service": "auth", "msg":"invalid token", "latency_ms":18}' >> logs/app.log
```

### Step 3: LogQL Query Results & Screenshots

#### Query 1: Select All Logs from the `app-logs` Stream
```logql
{job="app-logs", env="dev"}
```
* **Output:** Retrieves all 4 structured JSON log entries ingested from `logs/app.log` along with the log volume histogram.

![Query 1 - All Structured JSON Logs](screenshots/01-grafana-explore-all-logs.png)

---

#### Query 2: Line Filter for Lines Containing `"error"`
```logql
{job="app-logs"} |= "error"
```
* **Output:** Filters the stream down to the 2 log entries containing the substring `"error"` (`database timeout` from `orders` and `invalid token` from `auth`).

![Query 2 - Filter Error Logs](screenshots/02-query2-error-filter.png)

---

#### Query 3: Parse JSON Fields & Filter by Extracted Labels
```logql
{job="app-logs"} | json | service="orders" | level="error"
```
* **Output:** Parses the JSON log payload at query time and filters specifically for `service="orders"` and `level="error"`, returning the single `database timeout` event.

![Query 3 - JSON Parser and Field Filter](screenshots/03-query3-json-parser-filter.png)

---

#### Query 4: Log-Based Metric Query (`count_over_time`)
```logql
sum by (service) (count_over_time({job="app-logs"} | json | level="error" [5m]))
```
* **Output:** Converts filtered error log lines into a time-series metric graph showing error counts grouped by `service` over a 5-minute window.

![Query 4 - Log-Based Metric Graph](screenshots/04-query4-metric-graph.png)

---

## 5. Loki vs. Elasticsearch (ELK / OpenSearch) Comparison

| Dimension | Grafana Loki | Elasticsearch (ELK / OpenSearch) |
| :--- | :--- | :--- |
| **Indexing Model** | Indexes **only metadata labels**; raw log lines are stored compressed in chunks. | Builds a **full-text inverted index** across every word and field in every log line. |
| **Storage & Cost** | Lightweight and cost-effective; low RAM/CPU footprint; works natively with object storage (S3). | Higher memory, CPU, and disk footprint required to build and maintain inverted indices. |
| **Best Used For** | Kubernetes & Prometheus teams needing fast label-based log and metric correlation. | Complex ad-hoc full-text search, SIEM security analytics, and heavy text aggregations. |

> **Safety & Cardinality Rule:** Never turn unbounded values (such as `user_id`, `trace_id`, or `order_id`) into Loki stream labels. Always keep them inside the JSON log body and extract them dynamically at query time using `| json`.

---

## 6. Submission Checklist Explanations

### 1. How Promtail Tracks Its Reading Position (`positions.yaml`)
Promtail persists a state file at `/tmp/positions.yaml` containing a mapping of each tailed file path to its last-read byte offset (cursor position). When new lines are appended to `logs/app.log`, Promtail reads from that exact byte offset and updates `positions.yaml`. If Promtail restarts, it resumes from the saved offset rather than re-reading the entire file, preventing duplicate log entries.

### 2. Loki vs. Elasticsearch & Why Loki Is Paired with Prometheus
Elasticsearch indexes every word in every log message, making it powerful for full-text searches but expensive in compute and storage. Loki indexes only small sets of metadata labels and stores compressed log chunks, making it far cheaper to operate at scale. Because Loki uses Prometheus's exact label-matching model and service discovery, teams can correlate Prometheus alerts/metrics directly with Loki logs in Grafana using shared labels (`job`, `env`, `service`).

### 3. Why High-Cardinality Fields Belong in the Log Body
In Loki, every unique combination of stream labels creates a separate log stream and index entry. If unbounded high-cardinality fields (like `user_id` or `trace_id`) are promoted to labels, millions of streams are generated, causing index bloat, memory exhaustion, and slow queries (cardinality explosion). Keeping high-cardinality values inside the JSON log body preserves low label cardinality while still allowing filtering via `| json | trace_id="..."`.

---

## 7. Interview Questions & Answers

1. **Why do Kubernetes clusters require centralized logging instead of relying on `kubectl logs`?**  
   Kubernetes pods are ephemeral—when a pod crashes, gets evicted, or scales down, its local container logs on the node are deleted. Additionally, `kubectl logs` only inspects one pod/container at a time, whereas centralized logging aggregates logs across all nodes and replicas into a single searchable platform.

2. **How does Grafana Loki differ architecturally from Elasticsearch (ELK)?**  
   Elasticsearch builds a full-text inverted index for every token in every log line, requiring substantial RAM and disk I/O. Loki indexes only metadata labels (stream labels) and stores raw log lines in compressed chunks, trading full-text index overhead for lower cost and native Prometheus integration.

3. **What is the role of Promtail (or Fluent Bit / Grafana Alloy) in a logging pipeline?**  
   They act as lightweight log collection agents deployed on nodes or alongside containers. They discover log sources, tail log files, enrich logs with metadata labels (like pod name, namespace, or environment), track read offsets, and reliably ship batches to Loki.

4. **Why is structured JSON logging preferred over plain-text logging in production microservices?**  
   Structured JSON logs standardize field names (`level`, `service`, `latency_ms`, `trace_id`), eliminating brittle regex parsing. LogQL's `| json` parser can extract any field cleanly at query time for filtering, alerting, and metric computation.

5. **What is the difference between a Loki stream selector (`{job="..."}`) and a line filter (`|=`)?**  
   A **stream selector** (`{job="app-logs"}`) queries Loki's label index to locate matching compressed log chunks. A **line filter** (`|= "error"`) decompresses those selected chunks and scans the raw log text for matching substrings before running heavier parsers like `| json`.

6. **How do you convert log lines into metrics in LogQL (e.g., counting 5xx errors per minute)?**  
   By wrapping a log pipeline in a range vector aggregation such as `rate()` or `count_over_time()`. For example:  
   `sum by (service) (rate({job="app-logs"} | json | status >= 500 [1m]))`

7. **How do you prevent sensitive data (passwords, tokens, PII) from leaking into centralized logs?**  
   Enforce log sanitization/redaction at the application logger level before writing logs, scrub sensitive patterns in the log shipper pipeline (e.g., Promtail `replace` stages), and restrict access to log streams using RBAC and multi-tenant isolation in Loki/Grafana.

---

## 8. Cleanup, Cost & Safety Verification

* **Cleanup Executed:** All local containers and temporary volumes were stopped and removed using:
  ```bash
  docker compose down -v
  ```
* **Cost:** `$0.00` — Entire lab executed locally on Docker containers with zero AWS or cloud resources.
* **Security:** No credentials, API keys, JWTs, or PII were logged.
