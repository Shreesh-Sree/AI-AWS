from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path


def load_module(path: str):
    spec = spec_from_file_location("mod", path)
    module = module_from_spec(spec)
    assert spec and spec.loader
    spec.loader.exec_module(module)
    return module


def test_dedup_auto_merge():
    root = Path(__file__).resolve().parents[1]
    mod = load_module(str(root / "services" / "dedup-engine" / "src" / "handler.py"))

    event = {
        "ticket": {
            "requestId": "n1",
            "normalizedText": "power outage in street 8",
            "geo": {"lat": 13.08, "lon": 80.27},
        },
        "openCases": [
            {
                "ticketId": "t-1",
                "clusterId": "c-1",
                "status": "OPEN",
                "normalizedText": "power outage in street 8 area",
                "geo": {"lat": 13.081, "lon": 80.271},
            }
        ],
    }
    out = mod.lambda_handler(event, None)
    assert out["decision"] in {"AUTO_MERGE", "REVIEW_MERGE"}
    assert out["parentTicketId"] == "t-1"


def test_dedup_new_parent():
    root = Path(__file__).resolve().parents[1]
    mod = load_module(str(root / "services" / "dedup-engine" / "src" / "handler.py"))
    event = {
        "ticket": {"requestId": "n2", "normalizedText": "income tax refund delay"},
        "openCases": [],
    }
    out = mod.lambda_handler(event, None)
    assert out["decision"] == "NEW_PARENT"
