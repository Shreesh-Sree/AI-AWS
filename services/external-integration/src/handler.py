import csv
import io
import json
import os
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from typing import Any, Dict, List

import boto3

dynamodb = boto3.resource("dynamodb")
s3 = boto3.client("s3")


@dataclass
class IntegrationConfig:
    grievances_table: str
    fallback_bucket: str
    cpgrams_endpoint: str
    timeout_seconds: int

    @staticmethod
    def from_env() -> "IntegrationConfig":
        return IntegrationConfig(
            grievances_table=os.environ["GRIEVANCES_TABLE"],
            fallback_bucket=os.environ["FALLBACK_BUCKET"],
            cpgrams_endpoint=os.environ.get("CPGRAMS_ENDPOINT", ""),
            timeout_seconds=int(os.environ.get("OUTBOUND_TIMEOUT_SECONDS", "10")),
        )


def _mark_status(table, ticket_id: str, status: str, details: Dict[str, Any]) -> None:
    table.update_item(
        Key={"pk": f"TICKET#{ticket_id}", "sk": "STATE#OPEN"},
        UpdateExpression="SET integrationStatus = :s, integrationDetails = :d, updatedAt = :u",
        ExpressionAttributeValues={":s": status, ":d": details, ":u": int(time.time())},
    )


def _post_to_cpgrams(
    endpoint: str,
    payload: Dict[str, Any],
    timeout_seconds: int,
) -> Dict[str, Any]:
    body = json.dumps(payload).encode("utf-8")
    request = urllib.request.Request(
        endpoint,
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=timeout_seconds) as response:
            payload_raw = response.read().decode("utf-8")
            return json.loads(payload_raw) if payload_raw else {"status": "ok"}
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"cpgrams_http_error_{exc.code}") from exc


def _fallback_export(bucket: str, records: List[Dict[str, Any]]) -> str:
    out = io.StringIO()
    fieldnames = ["ticketId", "category", "priority", "summary", "createdAt"]
    writer = csv.DictWriter(out, fieldnames=fieldnames)
    writer.writeheader()
    for r in records:
        writer.writerow(
            {
                "ticketId": r.get("ticketId"),
                "category": r.get("category"),
                "priority": r.get("priority"),
                "summary": r.get("summary", ""),
                "createdAt": r.get("createdAt"),
            }
        )

    key = f"portal-fallback/grievanceflow-export-{int(time.time())}.csv"
    s3.put_object(
        Bucket=bucket,
        Key=key,
        Body=out.getvalue().encode("utf-8"),
        ContentType="text/csv",
    )
    return f"s3://{bucket}/{key}"


def lambda_handler(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    cfg = IntegrationConfig.from_env()
    table = dynamodb.Table(cfg.grievances_table)
    tickets = event.get("tickets", [])

    if not tickets:
        return {"status": "noop", "processed": 0}

    success = []
    failures = []
    for ticket in tickets:
        ticket_id = ticket["ticketId"]
        try:
            if cfg.cpgrams_endpoint:
                result = _post_to_cpgrams(cfg.cpgrams_endpoint, ticket, cfg.timeout_seconds)
                _mark_status(table, ticket_id, "SYNCED_API", result)
            else:
                raise RuntimeError("cpgrams_endpoint_not_configured")
            success.append(ticket_id)
        except Exception as exc:
            failures.append({"ticketId": ticket_id, "error": str(exc), "ticket": ticket})

    fallback_uri = None
    if failures:
        fallback_uri = _fallback_export(cfg.fallback_bucket, [f["ticket"] for f in failures])
        for item in failures:
            _mark_status(
                table,
                item["ticketId"],
                "PENDING_FALLBACK_EXPORT",
                {"error": item["error"], "fallbackUri": fallback_uri},
            )

    return {
        "status": "completed",
        "syncedCount": len(success),
        "failedCount": len(failures),
        "fallbackUri": fallback_uri,
    }


def reconcile(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    cfg = IntegrationConfig.from_env()
    table = dynamodb.Table(cfg.grievances_table)
    reconciled = 0

    for ticket_id in event.get("acknowledgedTicketIds", []):
        _mark_status(table, ticket_id, "RECONCILED", {"source": "manual_or_batch_ack"})
        reconciled += 1

    return {"reconciled": reconciled}
