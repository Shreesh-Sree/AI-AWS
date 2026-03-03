import json
import os
from typing import Any, Dict, List

import boto3

lambda_client = boto3.client("lambda")
dynamodb = boto3.resource("dynamodb")


def _invoke(function_name: str, payload: Dict[str, Any]) -> Dict[str, Any]:
    response = lambda_client.invoke(
        FunctionName=function_name,
        InvocationType="RequestResponse",
        Payload=json.dumps(payload).encode("utf-8"),
    )
    raw = response["Payload"].read().decode("utf-8")
    if not raw:
        return {}
    return json.loads(raw)


def _list_open_cases(table, category: str, limit: int = 50) -> List[Dict[str, Any]]:
    # Lightweight scan for MVP deployment readiness.
    response = table.scan(
        FilterExpression="#status = :open AND #category = :category",
        ExpressionAttributeNames={"#status": "status", "#category": "category"},
        ExpressionAttributeValues={":open": "OPEN", ":category": category},
        Limit=limit,
    )
    return response.get("Items", [])


def _create_ticket_via_workflow(workflow_fn: str, ticket_payload: Dict[str, Any]) -> Dict[str, Any]:
    event = {
        "requestContext": {"http": {"method": "POST"}},
        "rawPath": "/tickets",
        "body": json.dumps(ticket_payload),
    }
    response = _invoke(workflow_fn, event)
    if "body" in response and isinstance(response["body"], str):
        return json.loads(response["body"])
    return response


def lambda_handler(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    table = dynamodb.Table(os.environ["GRIEVANCES_TABLE"])
    ai_fn = os.environ["AI_ORCHESTRATOR_FUNCTION"]
    dedup_fn = os.environ["DEDUP_FUNCTION"]
    rag_fn = os.environ["RAG_FUNCTION"]
    workflow_fn = os.environ["WORKFLOW_API_FUNCTION"]

    processed = 0
    for record in event.get("Records", []):
        body = json.loads(record["body"])
        request_id = body["requestId"]
        payload = body["payload"]

        ai_out = _invoke(ai_fn, {"requestId": request_id, "payload": payload})
        open_cases = _list_open_cases(table, ai_out.get("category", "general.grievance"))

        dedup_payload = {
            "ticket": {
                "requestId": request_id,
                "normalizedText": ai_out["normalizedText"],
            },
            "openCases": [
                {
                    "ticketId": item.get("ticketId", ""),
                    "clusterId": item.get("clusterId", ""),
                    "status": item.get("status", ""),
                    "normalizedText": item.get("normalizedText", ""),
                    "geo": item.get("geo"),
                }
                for item in open_cases
            ],
        }
        dedup_out = _invoke(dedup_fn, dedup_payload)

        category = ai_out.get("category", "general.grievance")
        tier1 = category.startswith("welfare.") or category.startswith("employment.")
        rag_out: Dict[str, Any] = {}
        if tier1:
            rag_out = _invoke(
                rag_fn,
                {
                    "normalizedText": ai_out["normalizedText"],
                    "originalLanguage": ai_out.get("originalLanguage", "en"),
                    "category": category,
                },
            )

        status = "OPEN"
        draft_response = None
        if rag_out.get("resolutionType") == "AUTO_RESOLVED_TIER1":
            status = "RESOLVED"
            draft_response = rag_out.get("draftResponseEn")

        ticket_payload = {
            "ticketId": request_id,
            "priority": "HIGH" if ai_out.get("urgency", {}).get("isUrgent") else "NORMAL",
            "category": category,
            "draftResponse": draft_response,
            "citations": rag_out.get("citations", []),
        }
        _create_ticket_via_workflow(workflow_fn, ticket_payload)

        table.update_item(
            Key={"pk": f"TICKET#{request_id}", "sk": "STATE#OPEN"},
            UpdateExpression=(
                "SET normalizedText = :n, clusterId = :c, dedupDecision = :d, #status = :s"
            ),
            ExpressionAttributeNames={"#status": "status"},
            ExpressionAttributeValues={
                ":n": ai_out["normalizedText"],
                ":c": dedup_out.get("clusterId", f"cluster-{request_id}"),
                ":d": dedup_out.get("decision", "NEW_PARENT"),
                ":s": status,
            },
        )

        processed += 1

    return {"processed": processed}
