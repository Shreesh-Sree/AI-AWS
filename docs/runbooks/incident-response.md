# Incident Response Runbook

## Severity definitions

- Sev-1: Full intake outage, security breach, or incorrect mass auto-resolution.
- Sev-2: Partial region outage, elevated latency, major queue backlog.
- Sev-3: Non-critical defects and dashboard/reporting issues.

## Immediate actions

1. Trigger incident bridge and assign commander.
2. Freeze production deployments.
3. Validate blast radius:
   - API Gateway 5xx rates
   - Lambda error rates and DLQ depth
   - DynamoDB throttles
   - Bedrock/Transcribe API failures
4. Enable fallback mode:
   - Disable Tier-1 auto-resolution if confidence drop is detected.
   - Route all new cases to Tier-2 review.

## Communication

- Notify operations, security, and program owner.
- Publish citizen-facing status update if SLA impact > 30 minutes.

## Recovery

- Replay DLQ messages after fix validation.
- Verify reconciliation with external portals.
- Run post-incident quality checks on sampled decisions.

## Postmortem

- RCA within 48 hours.
- Corrective actions tracked with owners and due dates.
