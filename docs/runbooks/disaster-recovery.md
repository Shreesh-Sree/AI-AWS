# Disaster Recovery Runbook

## Backup controls

- DynamoDB point-in-time recovery enabled.
- S3 versioning enabled for all data buckets.
- IaC source-of-truth in version control for full environment rebuild.

## RTO and RPO targets

- RTO: 4 hours
- RPO: 15 minutes for ticket metadata, 1 hour for analytics aggregates

## DR procedure

1. Confirm regional disruption.
2. Promote secondary-region stack from IaC baseline.
3. Restore DynamoDB tables from latest PITR snapshot.
4. Enable intake DNS failover.
5. Replay unresolved workflow messages from replicated store.
6. Validate:
   - Intake acceptance
   - Officer queue access
   - Portal adapter sync

## DR drills

- Conduct quarterly DR simulation.
- Record evidence and remediation actions in compliance tracker.
