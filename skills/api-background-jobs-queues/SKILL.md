---
name: api-background-jobs-queues
description: >-
  Use when: Offloading slow or failure-prone work (PDF generation, video transcoding, bulk imports, third-party syncs) from HTTP request paths. Designs fault-tolerant asynchronous job queues with idempotent workers, visibility timeouts, exponential backoff, dead-letter queues (DLQ), and graceful worker shutdown. Produces: Typed job payload schemas and enqueue/dequeue validation. | Kích hoạt khi cần: Hàng đợi Background Jobs Tin cậy, Dead-Letter Queues và Workers - Thiết kế hàng đợi tác vụ bất đồng bộ chịu lỗi với worker idempotent, visibility timeouts, exponential backoff, dead-letter queues (DLQ) và tắt worker an toàn..
---

# Reliable Background Job Queues, Dead-Letter Queues, and Workers (Hàng đợi Background Jobs Tin cậy, Dead-Letter Queues và Workers)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Backend & API Architecture | **Repository:** `vbc-official/api-background-jobs-queues`
> **VI Summary:** Thiết kế hàng đợi tác vụ bất đồng bộ chịu lỗi với worker idempotent, visibility timeouts, exponential backoff, dead-letter queues (DLQ) và tắt worker an toàn.

## 1. When to Use / Khi nào kích hoạt
- Offloading slow or failure-prone work (PDF generation, video transcoding, bulk imports, third-party syncs) from HTTP request paths.
- Implementing reliable retries and dead-letter inspection for transient downstream failures.
- Scaling worker pools independently from web API servers.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- At-least-once delivery means idempotent consumers: every job handler must be safe to run twice with the same job_id.
- Small payloads, reference IDs: pass entity IDs and version numbers in queue messages rather than large mutable blobs.
- Bounded retries + DLQ: never retry infinitely; route poisoned messages to a Dead-Letter Queue with full error context.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Queue Backend** | BullMQ (Redis), SQS, RabbitMQ, Celery, Temporal, or PG-Boss. |
| **Job Types & SLAs** | Priority tiers, expected execution duration, and concurrency limits per tenant or external API. |
| **Retry & DLQ Policy** | Max retry attempts, backoff strategy, and alerting/replay workflow for DLQ items. |
| **Idempotency Mechanism** | How duplicate job executions are prevented from repeating side effects. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
### Step 1: Define Versioned Job Contracts
  - Create explicit schemas for every job type including job_id, schema_version, tenant_id, correlation_id, and entity_id.
  - Validate job payloads with Zod/Pydantic upon enqueue and dequeue; route invalid schemas directly to DLQ without retrying.

### Step 2: Configure Visibility Timeouts and Heartbeats
  - Set visibility/lock timeout greater than the 99th-percentile job duration, or extend locks via heartbeats for long-running tasks.
  - Configure per-queue concurrency and rate limits to avoid overwhelming downstream databases or third-party APIs.

### Step 3: Implement Idempotent Job Handlers
  - Use database unique constraints, state-machine guards (UPDATE ... WHERE status = 'PENDING'), or Redis locks keyed by job_id.
  - Separate permanent validation errors (fail immediately to DLQ) from transient errors (throw to trigger backoff retry).

### Step 4: Set Up Dead-Letter Queue and Alerting
  - Configure max_attempts (for example, 5-8 retries with exponential backoff + jitter) before moving jobs to the DLQ.
  - Emit metrics (queue_depth, job_duration_ms, dlq_count, oldest_queued_age) and alert when DLQ count > 0 or queue lag spikes.

### Step 5: Wire Graceful Worker Shutdown
  - Handle SIGTERM/SIGINT by pausing queue consumption, waiting for in-flight jobs to finish within terminationGracePeriodSeconds, and closing connections cleanly.
  - Verify interrupted jobs are cleanly re-queued or resumed on restart.

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- Visibility Timeout rule: visibility_timeout >= 2 * expected_max_job_duration (or use active lease renewal).
- Never store sensitive raw secrets or large binary files inside queue messages; store in DB/S3 and pass references.
- Every DLQ must have an operational runbook and a safe replay script.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Setting visibility timeout shorter than job execution time, causing a second worker to pick up and double-process the same job.
- [!] Retrying 400 Bad Request or missing-entity errors 10 times, wasting worker capacity before landing in the DLQ.
- [!] Killing worker containers abruptly on deploy without draining in-flight jobs.

### Verification Checklist
- [ ] Typed job payload schemas and enqueue/dequeue validation.
- [ ] Idempotent worker implementation with transient vs permanent error classification.
- [ ] Configured retry backoff, DLQ routing, and queue-lag alerts.
- [ ] Graceful SIGTERM shutdown handler verified in tests.
