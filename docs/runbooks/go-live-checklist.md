# Go-Live Checklist

## Security

- IAM least-privilege review completed.
- WAF attached to public APIs.
- KMS encryption verified for DynamoDB, S3, SQS, SNS.
- Secrets rotation policy enabled.

## Reliability

- DLQ replay tested in staging.
- Rollback procedure validated.
- DR restore drill completed in last 90 days.

## Quality

- Unit/integration tests green.
- Prompt regression suite passed.
- Tier-1 citation checks passed on acceptance dataset.
- Human review fallback tested for low-confidence flows.

## Operations

- On-call rotations confirmed.
- Runbooks reviewed and approved.
- CloudWatch dashboards and alarms active.

## Compliance

- Retention policies configured.
- Audit export verified.
- Pilot KPI baselines captured.
