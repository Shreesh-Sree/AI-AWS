import collections
import json
import os
from dataclasses import dataclass
from typing import Any, Dict, List

import boto3


def _sns_client():
    return boto3.client("sns")


@dataclass
class AnalyticsConfig:
    hotspot_multiplier: float
    min_volume: int
    alert_topic_arn: str

    @staticmethod
    def from_env() -> "AnalyticsConfig":
        return AnalyticsConfig(
            hotspot_multiplier=float(os.environ.get("HOTSPOT_MULTIPLIER", "4.0")),
            min_volume=int(os.environ.get("HOTSPOT_MIN_VOLUME", "10")),
            alert_topic_arn=os.environ.get("ALERT_TOPIC_ARN", ""),
        )


def _aggregate(events: List[Dict[str, Any]]) -> Dict[str, Dict[str, int]]:
    by_district = collections.Counter()
    by_category = collections.Counter()
    by_district_category = collections.Counter()
    for event in events:
        district = event.get("district", "UNKNOWN")
        category = event.get("category", "general.grievance")
        by_district[district] += 1
        by_category[category] += 1
        by_district_category[(district, category)] += 1
    return {
        "district": dict(by_district),
        "category": dict(by_category),
        "districtCategory": {f"{k[0]}::{k[1]}": v for k, v in by_district_category.items()},
    }


def _detect_hotspots(
    current_window: List[Dict[str, Any]],
    baseline_window: List[Dict[str, Any]],
    cfg: AnalyticsConfig,
) -> List[Dict[str, Any]]:
    cur = _aggregate(current_window)["districtCategory"]
    base = _aggregate(baseline_window)["districtCategory"]
    hotspots = []
    for key, cur_count in cur.items():
        base_count = max(1, base.get(key, 1))
        growth = cur_count / base_count
        if cur_count >= cfg.min_volume and growth >= cfg.hotspot_multiplier:
            district, category = key.split("::", 1)
            hotspots.append(
                {
                    "district": district,
                    "category": category,
                    "currentCount": cur_count,
                    "baselineCount": base_count,
                    "growth": round(growth, 2),
                    "severity": "HIGH" if growth >= cfg.hotspot_multiplier * 2 else "MEDIUM",
                }
            )
    return hotspots


def _publish_alerts(topic_arn: str, hotspots: List[Dict[str, Any]]) -> None:
    if not topic_arn or not hotspots:
        return
    _sns_client().publish(
        TopicArn=topic_arn,
        Subject="GrievanceFlow Hotspot Alert",
        Message=json.dumps({"hotspots": hotspots}),
    )


def lambda_handler(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    cfg = AnalyticsConfig.from_env()
    # API mode: return latest computed snapshots from query payload.
    if event.get("requestContext", {}).get("http", {}).get("method") == "GET":
        return {
            "statusCode": 200,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"hotspots": [], "aggregates": {"district": {}, "category": {}}}),
        }

    current = event.get("currentWindowEvents", [])
    baseline = event.get("baselineWindowEvents", [])
    aggregated = _aggregate(current)
    hotspots = _detect_hotspots(current, baseline, cfg)
    _publish_alerts(cfg.alert_topic_arn, hotspots)

    return {
        "aggregates": aggregated,
        "hotspots": hotspots,
        "alertCount": len(hotspots),
    }
