# Scope and Governance Baseline

## Operating model

- Pilot geography: Tamil Nadu.
- Pilot departments: Electricity Board and Public Distribution System.
- Intake channels in pilot: WhatsApp plus lightweight PWA.
- Auto-resolution enabled only for low-risk Tier-1 categories.

## Stakeholders

- Program owner: Nodal Administrator.
- Operations owner: Grievance Redressal Officer (GRO) leadership.
- Security owner: State cybersecurity cell.
- Data owner: Departmental data governance office.
- AI owner: Model governance board.

## Compliance and policy controls

- Data residency: all production data remains in AWS India regions.
- Encryption: KMS-managed encryption at rest and TLS 1.2+ in transit.
- PII handling:
  - PAN/Aadhaar-like patterns masked before storage in analytics views.
  - Raw sensitive payload access restricted to break-glass roles.
- Audit:
  - Immutable audit trails for every workflow transition and officer action.
  - Minimum retention: 7 years for grievance and resolution records.

## KPI framework

### Outcome KPIs

- Tier-1 auto-resolution rate: target 35-40%.
- Median Tier-2 handling time reduction: target >= 50%.
- SLA breach rate reduction: target >= 30% in pilot.
- Citizen first-response time (text): p95 < 3 seconds.
- Citizen first-response time (voice): p95 < 12 seconds.

### Quality KPIs

- Citation coverage for auto-resolved responses: 100%.
- Hallucination incident rate: < 0.5% sampled responses.
- Wrong-routing rate: < 3% of classified tickets.
- Duplicate merge precision: > 90%.

### Governance KPIs

- Weekly model review completion: 100%.
- Critical security patch SLA: <= 7 days.
- DR drill completion cadence: quarterly.

## Decision cadence

- Weekly: operational metrics and model quality review.
- Bi-weekly: security and compliance review.
- Monthly: policy source refresh and stale-doc audit.
- Quarterly: architecture and cost optimization review.
