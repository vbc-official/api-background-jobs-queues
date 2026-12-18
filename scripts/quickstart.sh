#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="034"
SKILL_SLUG="api-background-jobs-queues"
REPO_URL="https://github.com/vbc-official/api-background-jobs-queues.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Queue Backend" "BullMQ (Redis), SQS, RabbitMQ, Celery, Temporal, or PG-Boss."
  printf '  - %s: %s\n' "Job Types & SLAs" "Priority tiers, expected execution duration, and concurrency limits per tenant or external API."
  printf '  - %s: %s\n' "Retry & DLQ Policy" "Max retry attempts, backoff strategy, and alerting/replay workflow for DLQ items."
  printf '  - %s: %s\n' "Idempotency Mechanism" "How duplicate job executions are prevented from repeating side effects."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Typed job payload schemas and enqueue/dequeue validation."
  printf '%s\n' "2. [ ] Idempotent worker implementation with transient vs permanent error classification."
  printf '%s\n' "3. [ ] Configured retry backoff, DLQ routing, and queue-lag alerts."
  printf '%s\n' "4. [ ] Graceful SIGTERM shutdown handler verified in tests."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Define Versioned Job Contracts"
  printf '   - %s\n' "Create explicit schemas for every job type including job_id, schema_version, tenant_id, correlation_id, and entity_id."
  printf '   - %s\n' "Validate job payloads with Zod/Pydantic upon enqueue and dequeue; route invalid schemas directly to DLQ without retrying."
  printf '%s\n' "2. Configure Visibility Timeouts and Heartbeats"
  printf '   - %s\n' "Set visibility/lock timeout greater than the 99th-percentile job duration, or extend locks via heartbeats for long-running tasks."
  printf '   - %s\n' "Configure per-queue concurrency and rate limits to avoid overwhelming downstream databases or third-party APIs."
  printf '%s\n' "3. Implement Idempotent Job Handlers"
  printf '   - %s\n' "Use database unique constraints, state-machine guards (UPDATE ... WHERE status = 'PENDING'), or Redis locks keyed by job_id."
  printf '   - %s\n' "Separate permanent validation errors (fail immediately to DLQ) from transient errors (throw to trigger backoff retry)."
  printf '%s\n' "4. Set Up Dead-Letter Queue and Alerting"
  printf '   - %s\n' "Configure max_attempts (for example, 5-8 retries with exponential backoff + jitter) before moving jobs to the DLQ."
  printf '   - %s\n' "Emit metrics (queue_depth, job_duration_ms, dlq_count, oldest_queued_age) and alert when DLQ count > 0 or queue lag spikes."
  printf '%s\n' "5. Wire Graceful Worker Shutdown"
  printf '   - %s\n' "Handle SIGTERM/SIGINT by pausing queue consumption, waiting for in-flight jobs to finish within terminationGracePeriodSeconds, and closing connections cleanly."
  printf '   - %s\n' "Verify interrupted jobs are cleanly re-queued or resumed on restart."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "Visibility Timeout rule: visibility_timeout >= 2 * expected_max_job_duration (or use active lease renewal)."
  printf '  * %s\n' "Never store sensitive raw secrets or large binary files inside queue messages; store in DB/S3 and pass references."
  printf '  * %s\n' "Every DLQ must have an operational runbook and a safe replay script."
    ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
