import json
import os
import time
from dataclasses import dataclass
from typing import Any, Dict, List

import boto3
from boto3.dynamodb.conditions import Key

dynamodb = boto3.resource("dynamodb")


@dataclass
class WorkflowConfig:
    grievances_table: str
    default_sla_hours: int

    @staticmethod
    def from_env() -> "WorkflowConfig":
        return WorkflowConfig(
            grievances_table=os.environ["GRIEVANCES_TABLE"],
            default_sla_hours=int(os.environ.get("DEFAULT_SLA_HOURS", "48")),
        )


def _response(status: int, body: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def _ticket_item(ticket_id: str, payload: Dict[str, Any], cfg: WorkflowConfig) -> Dict[str, Any]:
    now = int(time.time())
    due = now + cfg.default_sla_hours * 3600
    return {
        "pk": f"TICKET#{ticket_id}",
        "sk": "STATE#OPEN",
        "gsi1pk": "STATUS#OPEN",
        "gsi1sk": f"DUE#{due}",
        "ticketId": ticket_id,
        "status": "OPEN",
        "priority": payload.get("priority", "NORMAL"),
        "category": payload.get("category", "general.grievance"),
        "draftResponse": payload.get("draftResponse"),
        "citations": payload.get("citations", []),
        "slaDueAt": due,
        "createdAt": now,
        "updatedAt": now,
    }


def _create_ticket(table, body: Dict[str, Any], cfg: WorkflowConfig) -> Dict[str, Any]:
    ticket_id = body["ticketId"]
    item = _ticket_item(ticket_id, body, cfg)
    table.put_item(Item=item)
    return {"ticketId": ticket_id, "status": item["status"], "slaDueAt": item["slaDueAt"]}


def _list_queue(table, status: str) -> List[Dict[str, Any]]:
    resp = table.query(
        IndexName="gsi1",
        KeyConditionExpression=Key("gsi1pk").eq(f"STATUS#{status}"),
        ScanIndexForward=True,
        Limit=100,
    )
    return resp.get("Items", [])


def _update_ticket_action(table, body: Dict[str, Any]) -> Dict[str, Any]:
    ticket_id = body["ticketId"]
    action = body["action"]
    now = int(time.time())

    if action == "APPROVE_DRAFT":
        status = "RESOLVED"
        resolution_text = body.get("finalResponse")
    elif action == "REQUEST_MORE_INFO":
        status = "PENDING_CITIZEN"
        resolution_text = body.get("question", "Please provide more details.")
    elif action == "ESCALATE":
        status = "ESCALATED"
        resolution_text = body.get("note", "Escalated by officer.")
    else:
        raise ValueError("unsupported_action")

    table.update_item(
        Key={"pk": f"TICKET#{ticket_id}", "sk": "STATE#OPEN"},
        UpdateExpression=(
            "SET #s = :s, #u = :u, gsi1pk = :gsi, officerAction = :act, resolutionText = :rt"
        ),
        ExpressionAttributeNames={"#s": "status", "#u": "updatedAt"},
        ExpressionAttributeValues={
            ":s": status,
            ":u": now,
            ":gsi": f"STATUS#{status}",
            ":act": action,
            ":rt": resolution_text,
        },
    )
    return {"ticketId": ticket_id, "status": status}


def _sla_check(table) -> Dict[str, Any]:
    now = int(time.time())
    items = _list_queue(table, "OPEN")
    breaches = [i for i in items if i.get("slaDueAt", now + 1) < now]
    return {"openCount": len(items), "breachCount": len(breaches), "breaches": breaches[:20]}


def lambda_handler(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    cfg = WorkflowConfig.from_env()
    table = dynamodb.Table(cfg.grievances_table)
    method = event.get("requestContext", {}).get("http", {}).get("method", "GET")
    path = event.get("rawPath", "")
    body = json.loads(event.get("body") or "{}")

    if method == "POST" and path.endswith("/tickets"):
        return _response(201, _create_ticket(table, body, cfg))

    if method == "GET" and path.endswith("/queue"):
        status = (event.get("queryStringParameters") or {}).get("status", "OPEN")
        return _response(200, {"items": _list_queue(table, status)})

    if method == "POST" and path.endswith("/actions"):
        try:
            return _response(200, _update_ticket_action(table, body))
        except ValueError as exc:
            return _response(400, {"error": str(exc)})

    if method == "GET" and path.endswith("/sla/check"):
        return _response(200, _sla_check(table))

    return _response(404, {"error": "not_found"})
