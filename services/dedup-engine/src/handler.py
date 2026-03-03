import hashlib
import math
import os
from dataclasses import dataclass
from typing import Any, Dict, List, Optional


@dataclass
class DedupConfig:
    similarity_threshold: float
    geo_radius_km: float
    max_age_hours: int
    auto_merge: bool

    @staticmethod
    def from_env() -> "DedupConfig":
        return DedupConfig(
            similarity_threshold=float(os.environ.get("SIMILARITY_THRESHOLD", "0.86")),
            geo_radius_km=float(os.environ.get("GEO_RADIUS_KM", "10")),
            max_age_hours=int(os.environ.get("MAX_AGE_HOURS", "72")),
            auto_merge=os.environ.get("AUTO_MERGE", "true").lower() == "true",
        )


def _vectorize(text: str, dims: int = 16) -> List[float]:
    vec = [0.0] * dims
    for token in text.lower().split():
        digest = hashlib.sha256(token.encode("utf-8")).digest()
        idx = digest[0] % dims
        vec[idx] += 1.0
    norm = math.sqrt(sum(x * x for x in vec))
    if norm == 0:
        return vec
    return [x / norm for x in vec]


def _cosine_similarity(a: List[float], b: List[float]) -> float:
    dot = sum(x * y for x, y in zip(a, b))
    mag_a = math.sqrt(sum(x * x for x in a))
    mag_b = math.sqrt(sum(y * y for y in b))
    if mag_a == 0 or mag_b == 0:
        return 0.0
    return dot / (mag_a * mag_b)


def _haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    dlat = math.radians(lat2 - lat1)
    dlon = math.radians(lon2 - lon1)
    a = (
        math.sin(dlat / 2) ** 2
        + math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(dlon / 2) ** 2
    )
    return 2 * r * math.asin(math.sqrt(a))


def _best_parent(
    new_ticket: Dict[str, Any], open_cases: List[Dict[str, Any]], cfg: DedupConfig
) -> Optional[Dict[str, Any]]:
    new_vec = _vectorize(new_ticket["normalizedText"])
    best = None
    best_score = 0.0

    for case in open_cases:
        if case.get("status") in {"CLOSED", "RESOLVED"}:
            continue
        geo = case.get("geo")
        if geo and new_ticket.get("geo"):
            dist = _haversine_km(
                new_ticket["geo"]["lat"],
                new_ticket["geo"]["lon"],
                geo["lat"],
                geo["lon"],
            )
            if dist > cfg.geo_radius_km:
                continue

        score = _cosine_similarity(new_vec, _vectorize(case["normalizedText"]))
        if score > best_score:
            best_score = score
            best = {**case, "similarity": round(score, 4)}

    if best and best_score >= cfg.similarity_threshold:
        return best
    return None


def lambda_handler(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    cfg = DedupConfig.from_env()
    new_ticket = event["ticket"]
    open_cases = event.get("openCases", [])
    parent = _best_parent(new_ticket, open_cases, cfg)

    if not parent:
        return {
            "decision": "NEW_PARENT",
            "clusterId": f"cluster-{new_ticket['requestId']}",
            "parentTicketId": None,
            "similarity": None,
            "requiresHumanReview": False,
        }

    can_merge = cfg.auto_merge and parent["similarity"] >= cfg.similarity_threshold + 0.03
    return {
        "decision": "AUTO_MERGE" if can_merge else "REVIEW_MERGE",
        "clusterId": parent.get("clusterId", f"cluster-{parent['ticketId']}"),
        "parentTicketId": parent["ticketId"],
        "similarity": parent["similarity"],
        "requiresHumanReview": not can_merge,
        "overrideOptions": ["FORCE_NEW_PARENT", "FORCE_MERGE", "REASSIGN_PARENT"],
    }
