#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");

const SKILL_SPEC = {
  "id": "034",
  "slug": "api-background-jobs-queues",
  "title": "Reliable Background Job Queues, Dead-Letter Queues, and Workers",
  "description": "Designs fault-tolerant asynchronous job queues with idempotent workers, visibility timeouts, exponential backoff, dead-letter queues (DLQ), and graceful worker shutdown.",
  "category": "Backend & API Architecture",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Queue Backend",
      "detail": "BullMQ (Redis), SQS, RabbitMQ, Celery, Temporal, or PG-Boss."
    },
    {
      "field": "Job Types & SLAs",
      "detail": "Priority tiers, expected execution duration, and concurrency limits per tenant or external API."
    },
    {
      "field": "Retry & DLQ Policy",
      "detail": "Max retry attempts, backoff strategy, and alerting/replay workflow for DLQ items."
    },
    {
      "field": "Idempotency Mechanism",
      "detail": "How duplicate job executions are prevented from repeating side effects."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Define Versioned Job Contracts",
      "actions": [
        "Create explicit schemas for every job type including job_id, schema_version, tenant_id, correlation_id, and entity_id.",
        "Validate job payloads with Zod/Pydantic upon enqueue and dequeue; route invalid schemas directly to DLQ without retrying."
      ]
    },
    {
      "stepTitle": "Configure Visibility Timeouts and Heartbeats",
      "actions": [
        "Set visibility/lock timeout greater than the 99th-percentile job duration, or extend locks via heartbeats for long-running tasks.",
        "Configure per-queue concurrency and rate limits to avoid overwhelming downstream databases or third-party APIs."
      ]
    },
    {
      "stepTitle": "Implement Idempotent Job Handlers",
      "actions": [
        "Use database unique constraints, state-machine guards (UPDATE ... WHERE status = 'PENDING'), or Redis locks keyed by job_id.",
        "Separate permanent validation errors (fail immediately to DLQ) from transient errors (throw to trigger backoff retry)."
      ]
    },
    {
      "stepTitle": "Set Up Dead-Letter Queue and Alerting",
      "actions": [
        "Configure max_attempts (for example, 5-8 retries with exponential backoff + jitter) before moving jobs to the DLQ.",
        "Emit metrics (queue_depth, job_duration_ms, dlq_count, oldest_queued_age) and alert when DLQ count > 0 or queue lag spikes."
      ]
    },
    {
      "stepTitle": "Wire Graceful Worker Shutdown",
      "actions": [
        "Handle SIGTERM/SIGINT by pausing queue consumption, waiting for in-flight jobs to finish within terminationGracePeriodSeconds, and closing connections cleanly.",
        "Verify interrupted jobs are cleanly re-queued or resumed on restart."
      ]
    }
  ],
  "rules": [
    "Visibility Timeout rule: visibility_timeout >= 2 * expected_max_job_duration (or use active lease renewal).",
    "Never store sensitive raw secrets or large binary files inside queue messages; store in DB/S3 and pass references.",
    "Every DLQ must have an operational runbook and a safe replay script."
  ],
  "pitfalls": [
    "Setting visibility timeout shorter than job execution time, causing a second worker to pick up and double-process the same job.",
    "Retrying 400 Bad Request or missing-entity errors 10 times, wasting worker capacity before landing in the DLQ.",
    "Killing worker containers abruptly on deploy without draining in-flight jobs."
  ],
  "checklist": [
    "Typed job payload schemas and enqueue/dequeue validation.",
    "Idempotent worker implementation with transient vs permanent error classification.",
    "Configured retry backoff, DLQ routing, and queue-lag alerts.",
    "Graceful SIGTERM shutdown handler verified in tests."
  ]
};

function buildTemplate() {
  const tpl = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    tpl[item.field] = "";
  }
  return tpl;
}

function validateInput(payload) {
  const present = [];
  const missing = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const val = payload[item.field];
    if (val === undefined || val === null || String(val).trim() === "") missing.push(item.field);
    else present.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const score = total > 0 ? Math.round((present.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missing.length === 0, readinessPercent: score, presentFields: present, missingFields: missing };
}

function main() {
  const args = process.argv.slice(2);
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const target = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(target, JSON.stringify(buildTemplate(), null, 2) + "\n", "utf8");
    console.log("Created template:", target);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const result = validateInput(JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")));
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  if (args.includes("--checklist")) {
    SKILL_SPEC.checklist.forEach((item, i) => console.log(`${i + 1}. [ ] ${item}`));
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    requiredFields: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (require.main === module) {
  main();
}

module.exports = { SKILL_SPEC, buildTemplate, validateInput };
