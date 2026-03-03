# Contributing

## Development setup

1. Create Python virtual environment and install deps.
2. Install frontend dependencies.
3. Run tests and lint before pushing.

## Pull request requirements

- Keep PRs focused and scoped.
- Include a clear description and test evidence.
- Ensure all CI checks pass.
- Do not commit generated artifacts or secrets.

## Quality gates

- `ruff check .`
- `pytest -q`
- `npm --prefix apps/admin-dashboard run build`
- terraform validation in CI
- policy guardrails and security scans in CI
