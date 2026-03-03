# Production Hardening Baseline

This repository now includes enterprise-grade controls aligned to high-maturity platform standards.

## Platform security controls

- End-to-end encryption in transit and at rest.
- KMS-backed data stores and encrypted log groups.
- Secrets managed in AWS Secrets Manager.
- WAF managed rules plus rate-based blocking.
- API route throttling and optional JWT auth for admin surfaces.

## Detection and compliance

- CloudTrail enabled for account activity auditing.
- AWS Config recorder and delivery channel enabled.
- GuardDuty detector enabled.
- Security Hub enabled.
- IAM Access Analyzer enabled.

## Reliability and operations

- SQS dead-letter queue with redrive policy.
- Lambda tracing enabled with X-Ray.
- CloudWatch alarms for API 5xx, Lambda errors, and DLQ backlog.
- Strict log retention and encrypted log groups.

## Supply chain and secure SDLC

- CodeQL static analysis workflow.
- Terraform misconfiguration scanning via tfsec.
- Dependency vulnerability scanning via pip-audit and Trivy.
- Dependabot enabled for GitHub Actions, pip, and npm.

## Remaining enterprise items (environment-specific)

- Organization-level SCP and account vending controls.
- Private connectivity model (VPC endpoints, egress controls) if mandated.
- HSM-backed key policies and key separation by data domain.
- Dedicated SIEM integration and alert routing policies.
