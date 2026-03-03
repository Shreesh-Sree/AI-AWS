# Security Policy

## Reporting a vulnerability

If you discover a security issue, do not open a public issue with exploit details.

Use a private disclosure channel with:

- affected component and file path
- reproduction steps
- severity assessment
- suggested mitigation (if available)

## Secrets handling

- Never commit real secrets in `.tfvars`, `.env`, or scripts.
- Use placeholders in tracked files and inject real values from secret managers or CI secrets.
- Rotate any credential immediately if accidentally exposed.

## Security controls in this repo

- WAF and API throttling
- CloudTrail, Config, GuardDuty, Security Hub, Access Analyzer
- least-privilege IAM role split for Lambda services
- CI security scans (CodeQL, tfsec, Trivy, pip-audit, gitleaks)
