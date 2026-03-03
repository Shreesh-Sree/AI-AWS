# Pilot Rollout Playbook

## Pilot scope

- State: Tamil Nadu.
- Departments: Electricity Board, Public Distribution System.
- Initial channels: WhatsApp + PWA.

## Rollout phases

### Phase A (Week 1)

- Enable intake, classification, and Tier-2-only resolution.
- Keep Tier-1 auto-resolution disabled.
- Validate routing precision and SLA timer correctness.

### Phase B (Week 2-3)

- Enable Tier-1 auto-resolution for low-risk informational categories:
  - PM Kisan installment status
  - PDS eligibility and status
  - EPFO claim status guidance
- Human audit sample rate: 30% of auto-resolved tickets.

### Phase C (Week 4+)

- Expand categories based on audit outcomes and confidence.
- Enable hotspot-triggered alerts to nodal admins.
- Start cross-department integration reconciliation reports.

## KPI monitoring cadence

- Daily:
  - Intake volume and first-response latency.
  - Open queue and SLA breach forecast.
  - Integration success and fallback export counts.
- Weekly:
  - Auto-resolution precision and citation compliance.
  - Duplicate clustering precision.
  - Citizen sentiment trend.
- Monthly:
  - Cost per grievance.
  - Officer productivity gain.
  - Fairness and language quality review.

## Iteration policy

- If hallucination incident rate > 0.5%, immediately disable Tier-1 for impacted category.
- If wrong-routing > 3%, tighten classification confidence threshold and increase human review.
- If queue breach risk > 10%, increase urgency routing and staffing in affected department.
