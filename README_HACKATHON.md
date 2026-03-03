# GrievanceFlow Hackathon Build Guide (48 Hours, <$50 Target)

This guide is a focused build and operation handbook for running GrievanceFlow in hackathon mode with strict cost controls and fast demo reliability.

## 1) Goal

Build and demo a working AI grievance workflow in 48 hours while keeping cloud spend under $50.

### Core outcomes for demo

- Voice or text intake via WhatsApp/PWA.
- AI triage and category mapping.
- Semantic de-duplication and clustering.
- Tier-1 auto-resolution (where applicable) with citations.
- Officer queue and basic analytics/hotspot view.

## 2) Hackathon Cost Strategy

Use a reduced-cost profile from `infra/terraform/envs/hackathon.tfvars`.

### Cost controls included

- Lower API throttles.
- DR disabled.
- OpenTelemetry disabled.
- SIEM export disabled.
- JWT mandatory mode disabled (can still configure JWT optionally).
- Single-region deployment.

### Keep expensive paths constrained

- Limit high-volume voice testing.
- Use short prompts and small expected output sizes.
- Use sampled datasets for demo flow, not large load testing.
- Tear down resources immediately after final demo.

## 3) Prerequisites

- AWS CLI v2 configured with valid account access.
- Terraform CLI installed and in PATH.
- Python 3.11+ and Node.js 20+.

## 4) One-Time Setup

```powershell
python -m venv .venv
.\.venv\Scripts\python -m pip install -r requirements-dev.txt
npm --prefix apps/admin-dashboard install
```

Verify AWS SDK and credentials:

```powershell
./scripts/verify-aws-sdk.ps1
```

## 5) Configure Hackathon Variables

Edit `infra/terraform/envs/hackathon.tfvars`:

- Set `webhook_secret`.
- Set `bedrock_kb_id`.
- Set `bedrock_model_arn`.
- Keep `dr_enabled=false`, `siem_export_enabled=false`, `otel_enabled=false`.

## 6) Deploy in Hackathon Mode

```powershell
./scripts/deploy-hackathon.ps1
```

This performs:

1. preflight checks
2. terraform init/plan/apply using `hackathon.tfvars`
3. frontend build + publish with API endpoint injection

## 7) Demo Flow (Recommended)

1. Submit complaint via PWA or WhatsApp.
2. Show intake acceptance (`202`) and queue behavior.
3. Show officer queue item in dashboard.
4. Show one Tier-1 auto-resolved case with citations.
5. Show one duplicated case merged into parent cluster.
6. Show hotspot alert example from sample data.

## 8) Quick API Smoke Tests

After deployment:

- `POST /pwa/intake` -> `202`
- `POST /webhooks/whatsapp` -> `202`
- `GET /queue?status=OPEN` -> `200`
- `GET /analytics/hotspots` -> `200`

## 9) Budget Guardrails

Create AWS Budgets manually in the console (recommended):

- Alert threshold 1: `$25` (email)
- Alert threshold 2: `$45` (email + immediate action)

Operational budget discipline:

- Avoid continuous test loops.
- Avoid repeated transcription of long audio files.
- Keep Bedrock calls small and relevant.

## 10) Performance vs Cost Trade-Off

For hackathon, prioritize:

- reliable demo behavior
- deterministic inputs
- fast operator dashboard response

Do not prioritize:

- full production telemetry fan-out
- full SIEM pipeline
- multi-region failover drills

## 11) Tear Down Immediately After Demo

```powershell
./scripts/destroy-hackathon.ps1
```

This is the most important cost-control action.

## 12) Hackathon Troubleshooting

- Terraform fails:
  - run `./scripts/preflight-check.ps1`
  - confirm credentials with `aws sts get-caller-identity`
- No dashboard data:
  - verify `apps/admin-dashboard/.env` has correct `VITE_API_BASE`
- Intake rejected:
  - verify webhook secret and payload shape
- Cost rises too quickly:
  - reduce test traffic
  - stop voice-heavy tests
  - tear down when idle

## 13) What to Re-Enable Post-Hackathon

Before pilot/production, re-enable:

- `jwt_mandatory_mode=true` with proper issuer/audience
- `siem_export_enabled=true`
- `otel_enabled=true`
- `dr_enabled=true`
- stricter security/performance policies from `README.md`
