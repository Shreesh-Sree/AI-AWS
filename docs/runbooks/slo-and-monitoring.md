# SLO and Monitoring Baseline

## Service level objectives

- Intake API availability: 99.9%
- Intake acknowledgement latency:
  - Text p95 < 3s
  - Voice p95 < 12s
- Tier-1 citation compliance: 100%
- Queue freshness: dashboard lag < 60 seconds

## Alerting thresholds

- API 5xx > 2% for 5 minutes.
- Lambda errors > 1% for 5 minutes.
- Workflow DLQ > 100 messages.
- SLA breach risk > 10% of open queue.
- Hallucination sentinel test failure in prod canary.

## Dashboards

- Citizen intake health.
- AI pipeline latency and confidence distribution.
- GRO operations queue and SLA trend.
- External integration success/failure and reconciliation lag.
