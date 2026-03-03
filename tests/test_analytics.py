from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path


def load_module(path: str):
    spec = spec_from_file_location("analytics_mod", path)
    module = module_from_spec(spec)
    assert spec and spec.loader
    spec.loader.exec_module(module)
    return module


def test_hotspot_detection():
    root = Path(__file__).resolve().parents[1]
    mod = load_module(str(root / "services" / "analytics-pipeline" / "src" / "handler.py"))

    current = [
        {"district": "Chennai", "category": "utilities.electricity.outage"}
        for _ in range(20)
    ]
    baseline = [
        {"district": "Chennai", "category": "utilities.electricity.outage"}
        for _ in range(4)
    ]
    out = mod.lambda_handler(
        {"currentWindowEvents": current, "baselineWindowEvents": baseline},
        None,
    )
    assert out["alertCount"] >= 1
