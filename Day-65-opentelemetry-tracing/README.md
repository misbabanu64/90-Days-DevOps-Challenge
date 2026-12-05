# Day 65 — OpenTelemetry & Distributed Tracing

**Assignment:** Vendor-Neutral Telemetry, OTel Collector & Trace Analysis  
**Focus:** Distributed Tracing Architecture, OpenTelemetry Collector Pipeline, Jaeger Trace Waterfall Inspection & Sampling Strategies

---

## 1. Objective & Overview

In modern microservice architectures, a single user request often traverses dozens of independent services. While **metrics** tell us *that* latency is high or errors are spiking, and **logs** tell us *what* happened inside a single service, neither can easily pinpoint *where* a request slowed down across service boundaries.

In this lab, I deployed a completely local, zero-cost observability stack using **Docker Compose**, consisting of:
- **OpenTelemetry (OTel) Collector (`otel/opentelemetry-collector-contrib:0.109.0`):** A vendor-neutral proxy that receives telemetry over OTLP (gRPC & HTTP), batches it, and exports it to multiple backends simultaneously.
- **Jaeger All-in-One (`jaegertracing/all-in-one:1.60`):** A distributed tracing backend and web UI (`http://localhost:16686`) for visualizing end-to-end trace waterfalls and span metadata.
- **Telemetrygen (`telemetrygen:v0.109.0`):** An official OTel utility used to emit synthetic traces for `checkout-service` (normal multi-span traces) and `payment-service` (error traces).

---

## 2. Project Structure

```text
Day-65-opentelemetry-tracing/
├── docker-compose.yml
├── otel-collector-config.yaml
├── screenshots/
│   ├── 01-jaeger-checkout-traces.png
│   └── 02-jaeger-trace-waterfall.png
└── README.md
```

---

## 3. Architecture & Pipeline Flow

```text
+-----------------------+       OTLP (gRPC :4317 / HTTP :4318)       +-----------------------------------+
|  Instrumented App /   | -----------------------------------------> |      OpenTelemetry Collector      |
|  telemetrygen CLI     |                                            |                                   |
+-----------------------+                                            |  1. Receiver: otlp                |
                                                                     |  2. Processor: batch (timeout 2s) |
                                                                     |  3. Exporters:                    |
                                                                     |     ├── otlp/jaeger (jaeger:4317) |
                                                                     |     └── debug (stdout logs)       |
                                                                     +-----------------+-----------------+
                                                                                       |
                                                                      +----------------+----------------+
                                                                      |                                 |
                                                                      v                                 v
                                                       +-----------------------------+   +-----------------------------+
                                                       |       Jaeger Backend        |   |    Container Stdout Logs    |
                                                       |   Web UI: localhost:16686   |   |  (Debug Exporter Output)    |
                                                       +-----------------------------+   +-----------------------------+
```

---

## 4. Configuration Files

### `otel-collector-config.yaml`
Configures the OTel Collector pipeline with OTLP receivers (gRPC on `4317` and HTTP on `4318`), a `batch` processor, and dual exporters (`otlp/jaeger` and `debug`).

```yaml
receivers:
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
      http:
        endpoint: 0.0.0.0:4318

processors:
  batch:
    timeout: 2s

exporters:
  otlp/jaeger:
    endpoint: jaeger:4317
    tls:
      insecure: true
  debug:
    verbosity: normal

service:
  pipelines:
    traces:
      receivers: [otlp]
      processors: [batch]
      exporters: [otlp/jaeger, debug]
```

### `docker-compose.yml`
Runs Jaeger and the OpenTelemetry Collector locally on a shared Docker bridge network.

```yaml
services:
  jaeger:
    image: jaegertracing/all-in-one:1.60
    container_name: day65-jaeger
    ports:
      - "16686:16686" # Jaeger Web UI
    environment:
      - COLLECTOR_OTLP_ENABLED=true

  otel-collector:
    image: otel/opentelemetry-collector-contrib:0.109.0
    container_name: day65-otel-collector
    command: ["--config=/etc/otelcol-contrib/config.yaml"]
    volumes:
      - ./otel-collector-config.yaml:/etc/otelcol-contrib/config.yaml:ro
    ports:
      - "4317:4317" # OTLP gRPC
      - "4318:4318" # OTLP HTTP
    depends_on:
      - jaeger
```

---

## 5. Step-by-Step Execution & Verification

### Step 1: Start the Local Stack
```bash
docker compose up -d
docker compose ps
```

### Step 2: Emit Normal Traces (`checkout-service`)
Generated 5 traces, each containing 1 root span (`lets-go`) and 3 child spans (`okey-dokey-0`, `okey-dokey-1`, `okey-dokey-2`):
```bash
docker run --rm --network host \
  ghcr.io/open-telemetry/opentelemetry-collector-contrib/telemetrygen:v0.109.0 \
  traces --otlp-endpoint=localhost:4317 --otlp-insecure \
  --service=checkout-service --traces=5 --child-spans=3
```

### Step 3: Emit Error Traces (`payment-service`)
Simulated failing spans with `--status-code=Error` to verify error filtering (`error=true`) in Jaeger UI:
```bash
docker run --rm --network host \
  ghcr.io/open-telemetry/opentelemetry-collector-contrib/telemetrygen:v0.109.0 \
  traces --otlp-endpoint=localhost:4317 --otlp-insecure \
  --service=payment-service --status-code=Error
```

### Step 4: Collector Debug Exporter Logs Snippet
Command executed:
```bash
docker compose logs otel-collector | tail -n 20
```

Captured output confirming the `debug` exporter received and processed spans from both services:
```text
day65-otel-collector  | 2026-12-05T10:14:50.900Z        info    TracesExporter  {"kind": "exporter", "data_type": "traces", "name": "debug", "resource spans": 1, "spans": 20}
day65-otel-collector  | 2026-12-05T10:14:50.908Z        info    okey-dokey-0 4c7a7660bed93377f9fbe63b6145aa05 61f4569b4672f279 net.peer.ip=1.2.3.4 peer.service=telemetrygen-client
day65-otel-collector  |         okey-dokey-1 4c7a7660bed93377f9fbe63b6145aa05 c9e1d518165db296 net.peer.ip=1.2.3.4 peer.service=telemetrygen-client
day65-otel-collector  |         okey-dokey-2 4c7a7660bed93377f9fbe63b6145aa05 8037deed4d9201ab net.peer.ip=1.2.3.4 peer.service=telemetrygen-client
day65-otel-collector  |         lets-go 4c7a7660bed93377f9fbe63b6145aa05 8981cafd8a35a2cb net.peer.ip=1.2.3.4 peer.service=telemetrygen-server
day65-otel-collector  |         {"kind": "exporter", "data_type": "traces", "name": "debug"}
day65-otel-collector  | 2026-12-05T10:33:25.620Z        info    TracesExporter  {"kind": "exporter", "data_type": "traces", "name": "debug", "resource spans": 1, "spans": 2}
day65-otel-collector  | 2026-12-05T10:33:25.624Z        info    okey-dokey-0 4dfaf5a2b196abe3fbb8e37cd577cc52 15077aa2a56d55b7 net.peer.ip=1.2.3.4 peer.service=telemetrygen-client
day65-otel-collector  |         lets-go 4dfaf5a2b196abe3fbb8e37cd577cc52 1bb680de85976d90 net.peer.ip=1.2.3.4 peer.service=telemetrygen-server
day65-otel-collector  |         {"kind": "exporter", "data_type": "traces", "name": "debug"}
```

### Step 5: Safe Cleanup
Stopped and removed all containers and networks after verification:
```bash
docker compose down -v
```

---

## 6. Jaeger UI Evidence (Screenshots)

### 1. Trace List for `checkout-service`
Displays the emitted traces in Jaeger UI (`http://localhost:16686`) filtered by `checkout-service`, showing total span count (4 spans per trace) and latency duration (`369µs`).

![Jaeger Checkout Service Traces](screenshots/01-jaeger-checkout-traces.png)

### 2. Expanded Trace Waterfall & Span Attributes
Displays the hierarchical parent-child relationship (`lets-go` root span and `okey-dokey-0`, `okey-dokey-1`, `okey-dokey-2` child spans) along with span tags (`internal.span.format=otlp`, `net.peer.ip=1.2.3.4`, `otel.library.name=telemetrygen`, `peer.service=telemetrygen-client`, `span.kind=server`).

![Jaeger Trace Waterfall](screenshots/02-jaeger-trace-waterfall.png)

---

## 7. Core Concepts & Submission Explanations

### Trace vs. Span & Context Propagation (`traceparent`)
- **Trace:** Represents the complete end-to-end journey of a single request as it flows through a distributed system. Every span belonging to that request shares a globally unique 16-byte **`trace_id`**.
- **Span:** Represents a single timed unit of work (such as an HTTP call, RPC, or database query) within a trace. Each span has its own 8-byte **`span_id`**, start/end timestamps, attributes/tags, status code, and a **`parent_span_id`** pointing to the span that invoked it (except the root span, which has no parent).
- **How `traceparent` Connects Microservices:** When Service A calls Service B over HTTP, OpenTelemetry injects the W3C **`traceparent`** header into the outgoing HTTP request (format: `00-<trace_id>-<parent_span_id>-<trace_flags>`). Service B extracts this header, adopts the same `trace_id`, and sets Service A's `span_id` as its `parent_span_id`. This stitches independent service operations into a single unified waterfall trace.

### Head-Based Sampling vs. Tail-Based Sampling

| Feature | Head-Based Sampling | Tail-Based Sampling |
| :--- | :--- | :--- |
| **Decision Point** | Made at the very start of the request (at the root span) before execution finishes. | Made after all spans of the trace have completed and arrived at the OTel Collector. |
| **Selection Logic** | Typically probabilistic/fixed percentage (e.g., sample 10% of all incoming requests). | Intelligent/policy-based (e.g., keep 100% of traces with `status=Error` or latency > 2s, sample 5% of healthy traffic). |
| **Resource Overhead** | Very low memory and CPU overhead; dropped traces are never exported. | Higher memory and compute overhead because the Collector must buffer spans in memory until the trace completes. |
| **Trade-off / Risk** | May drop rare, critical error traces or latency spikes if they fall outside the sampled percentage. | Requires stateful routing (load-balancing by `trace_id`) so all spans of a trace reach the same Collector instance. |

---

## 8. Interview Questions & Answers

1. **What problem does distributed tracing solve that metrics and logs alone cannot?**  
   Metrics provide aggregated numerical trends (e.g., p99 latency increased) and logs provide isolated event details per container, but neither preserves causal parent-child relationships across network hops. Distributed tracing reconstructs the exact request path across microservices, pinpointing which specific downstream service, database query, or synchronous/asynchronous call caused latency or failure.

2. **Explain the relationship between a Trace, a Span, `trace_id`, and `parent_span_id`.**  
   A **Trace** is a directed acyclic graph (DAG) of **Spans**. All spans in one request share the same `trace_id`. Each span has a unique `span_id` and references its caller via `parent_span_id`, enabling backends like Jaeger to render nested waterfall timelines.

3. **What is OpenTelemetry, and why do organizations adopt it instead of vendor-specific agents?**  
   OpenTelemetry (OTel) is a CNCF open-source, vendor-neutral observability framework providing unified APIs, SDKs, and the OTLP protocol for traces, metrics, and logs. Organizations adopt it to avoid vendor lock-in—teams instrument code once and can switch or dual-ship telemetry to Jaeger, Grafana Tempo, Datadog, or New Relic simply by updating the OTel Collector configuration.

4. **Describe the three stages of an OpenTelemetry Collector pipeline.**  
   - **Receivers:** Ingest telemetry data in push or pull formats (e.g., `otlp` via gRPC/HTTP, Prometheus, Jaeger).  
   - **Processors:** Transform, batch, filter, or scrub sensitive data (PII/auth headers) in memory (e.g., `batch`, `memory_limiter`, `attributes`).  
   - **Exporters:** Send processed telemetry to one or more destinations (e.g., `otlp/jaeger`, `prometheusremotewrite`, `debug`).

5. **How does context propagation work across HTTP calls between microservices?**  
   Using propagators (defaulting to W3C TraceContext), the client service serializes the active `trace_id` and `span_id` into the `traceparent` HTTP header. The receiving service deserializes the header via middleware/auto-instrumentation and creates child spans linked to that context.

6. **When would you use Head-Based Sampling vs. Tail-Based Sampling?**  
   Use **head-based sampling** in extremely high-throughput, cost-sensitive systems where predictable low overhead is the top priority. Use **tail-based sampling** in production microservices where capturing 100% of anomalous behavior (errors and high-latency outliers) is critical for root-cause analysis.

7. **How do you correlate Metrics, Logs, and Traces together during a high-latency production incident?**  
   Start with **Metrics** (e.g., Prometheus alert on high p99 latency for `/checkout`) -> use **Exemplars** or query **Traces** in Jaeger/Tempo filtered by service and min-duration to find a slow `trace_id` -> inspect the waterfall to identify the bottleneck span -> copy the `trace_id` (injected into structured JSON logs) and query **Logs** in Grafana Loki to see the exact stack trace or error message for that request.

---

## 9. Production Security & Best Practices

- **Transport Security:** Always enable TLS/mTLS (`tls.insecure: false` with valid certificates) on OTLP gRPC (`4317`) and HTTP (`4318`) endpoints in production.
- **PII & Secret Scrubbing:** Use OTel Collector `attributes` or `transform` processors to redact sensitive headers (`Authorization`, `Cookie`), credit card numbers, or user PII before exporting traces to external backends.
- **Resource Protection:** Always configure the `memory_limiter` processor ahead of `batch` in production Collectors to prevent Out-Of-Memory (OOM) crashes during traffic spikes.
