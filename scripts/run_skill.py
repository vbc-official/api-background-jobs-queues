#!/usr/bin/env python3
"""Python runner and input validator for api-background-jobs-queues."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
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
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
