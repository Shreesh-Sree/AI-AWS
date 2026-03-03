import json
import sys
from pathlib import Path


def evaluate(kpis: dict) -> dict:
    blockers = []
    if kpis.get("citationCoverage", 0) < 1.0:
        blockers.append("citationCoverage_below_100_percent")
    if kpis.get("hallucinationIncidentRate", 1) > 0.005:
        blockers.append("hallucination_rate_too_high")
    if kpis.get("wrongRoutingRate", 1) > 0.03:
        blockers.append("wrong_routing_rate_too_high")
    if kpis.get("slaBreachRate", 1) > 0.1:
        blockers.append("sla_breach_rate_too_high")
    return {"approved": len(blockers) == 0, "blockers": blockers}


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: python tools/pilot_gate.py <kpi-json-file>")
        return 2

    path = Path(sys.argv[1])
    payload = json.loads(path.read_text(encoding="utf-8"))
    decision = evaluate(payload.get("kpis", {}))
    print(json.dumps(decision, indent=2))
    return 0 if decision["approved"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
