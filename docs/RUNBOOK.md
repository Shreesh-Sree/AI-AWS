# GrievanceFlow Operations Runbook

This runbook is for on-call engineers and operations leads handling production incidents, degraded service, and recovery events.

## 1) Service Ownership

- Platform and infra: Terraform and deployment pipelines.
- Intake reliability: `services/intake-api/` and queue entry.
- AI and triage quality: `services/ai-orchestrator/`, `services/dedup-engine/`, `services/ai-orchestrator/src/rag_resolver.py`.
- Case workflow and SLA: `services/workflow-api/`.
- Analytics and hotspot notifications: `services/analytics-pipeline/`.
- External integration reliability: `services/external-integration/`.

## 2) Key SLIs and Alarms

- API Gateway 5xx rate.
- intake-api Lambda errors.
- workflow DLQ depth.
- Queue backlog growth rate.
- Ticket SLA breach count.
- Tier-1 fallback escalation ratio.

## 3) Incident Severity

- Sev-1: Full outage, critical data loss risk, security event.
- Sev-2: Partial outage, significant performance degradation, external sync backlog.
- Sev-3: Non-critical functional issue or analytics/reporting degradation.

## 4) Initial Triage Checklist

1. Confirm blast radius:
   - affected routes
   - affected region
   - affected personas (citizen or officer)
2. Check alarms and dashboards:
   - API 5xx
   - Lambda error metrics
   - SQS backlog and DLQ
3. Determine failure domain:
   - edge/perimeter
   - Lambda logic
   - dependency (Bedrock/Translate/etc.)
   - data store or integration adapter

## 5) Runbook by Failure Pattern

### A) Intake route failure

- Symptom: `POST /webhooks/whatsapp` or `POST /pwa/intake` failing.
- Actions:
  1. Validate API Gateway and WAF metrics.
  2. Check intake Lambda CloudWatch logs.
  3. Confirm webhook secret consistency.
  4. Verify SQS send permissions and queue health.
  5. Roll back latest deployment if regression detected.

### B) Queue backlog spike

- Symptom: workflow queue depth rising rapidly.
- Actions:
  1. Check worker Lambda concurrency and errors.
  2. Inspect `pipeline-worker` logs for dependency failures.
  3. Temporarily increase reserved concurrency if safe.
  4. Pause optional downstream tasks if needed.
  5. After fix, verify backlog drain trend.

### C) High DLQ growth

- Symptom: DLQ alarm triggered.
- Actions:
  1. Sample DLQ payloads and categorize root cause.
  2. Fix deterministic code/config bug.
  3. Re-drive messages in controlled batches.
  4. Confirm no repeat failure pattern.

### D) AI degradation or high fallback

- Symptom: Tier-1 auto-resolution drops or escalations spike.
- Actions:
  1. Check Bedrock and NLP dependency health.
  2. Confirm KB IDs, model ARN, and prompt config.
  3. Inspect citation count and abstain behavior.
  4. Temporarily force human-in-loop mode for impacted categories.

### E) External sync failures

- Symptom: CPGRAMS/state adapter errors.
- Actions:
  1. Inspect external integration logs.
  2. Check endpoint reachability and auth.
  3. Enable fallback export path and track reconciliation.
  4. Replay unsynced cases when dependency recovers.

## 6) Security Event Procedure

1. Freeze deploys and revoke high-risk credentials.
2. Capture logs and traces for forensic preservation.
3. Verify IAM role changes and secret access paths.
4. Confirm WAF effectiveness and suspicious IP patterns.
5. Notify security stakeholders and begin containment.

## 7) DR Invocation Criteria

Trigger DR process if:

- primary region sustained outage exceeds business RTO threshold;
- data-plane errors prevent intake/workflow continuity;
- recovery in primary is not feasible in required window.

## 8) DR Steps (Scaffolded)

1. Confirm `dr_enabled` infrastructure readiness.
2. Validate replica health:
   - S3 replication status
   - DynamoDB replica status
3. Promote traffic strategy according to operational plan.
4. Validate critical paths in DR region:
   - intake
   - workflow state updates
   - officer actions
5. Continue degraded operations until primary recovery.

## 9) Post-Incident Requirements

- Publish RCA within 48 hours.
- Add detection improvements (new alarms/queries).
- Add regression tests for identified defect.
- Update this runbook if procedure gaps are found.

## 10) Fast Commands for Operators

- Verify AWS identity:
  - `aws sts get-caller-identity`
- Run backend tests:
  - `.\.venv\Scripts\python -m pytest -q`
- Run lints:
  - `.\.venv\Scripts\python -m ruff check .`
- Build dashboard:
  - `cd apps/admin-dashboard && npm run build`

## 11) Escalation Matrix (Template)

- L1 platform on-call: primary triage and mitigation.
- L2 service owners: component-level bug fixes.
- L3 security/compliance owners: security and audit events.
- Program stakeholders: external communications and status updates.
