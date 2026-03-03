# ADR-0001: Serverless AWS Baseline

## Status

Accepted

## Context

GrievanceFlow needs national-scale elasticity, low idle cost, and strong managed-service security controls with a small platform team.

## Decision

- Use API Gateway + Lambda + SQS for core asynchronous request handling.
- Use DynamoDB for grievance operational data and state transitions.
- Use S3 for raw media, knowledge artifacts, and audit exports.
- Use Bedrock + Knowledge Bases for RAG and pre-drafted response generation.
- Use managed security controls (KMS, WAF, CloudTrail, Config, Security Hub).

## Consequences

- Positive: rapid scaling, lower ops burden, strong auditability.
- Trade-off: runtime limits and integration complexity across many managed services.
