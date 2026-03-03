import base64
import hashlib
import hmac
import json
import os
import time
import uuid
from dataclasses import dataclass
from typing import Any, Dict, Optional

import boto3
from botocore.exceptions import ClientError

dynamodb = boto3.resource("dynamodb")
sqs = boto3.client("sqs")
secretsmanager = boto3.client("secretsmanager")


@dataclass
class Config:
    grievances_table: str
    workflow_queue_url: str
    webhook_secret: str

    @staticmethod
    def from_env() -> "Config":
        secret = os.environ.get("WEBHOOK_SECRET", "")
        secret_arn = os.environ.get("WEBHOOK_SECRET_ARN", "")
        if not secret and secret_arn:
            secret = secretsmanager.get_secret_value(SecretId=secret_arn).get("SecretString", "")
        return Config(
            grievances_table=os.environ["GRIEVANCES_TABLE"],
            workflow_queue_url=os.environ["WORKFLOW_QUEUE_URL"],
            webhook_secret=secret,
        )


def _json_response(status: int, body: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def _read_body(event: Dict[str, Any]) -> str:
    body = event.get("body") or ""
    if event.get("isBase64Encoded"):
        return base64.b64decode(body).decode("utf-8")
    return body


def _verify_signature(headers: Dict[str, str], body: str, secret: str) -> bool:
    if not secret:
        return True

    signature = (
        headers.get("x-signature")
        or headers.get("X-Signature")
        or headers.get("x-hub-signature-256")
        or ""
    )
    if not signature:
        return False

    expected = hmac.new(secret.encode("utf-8"), body.encode("utf-8"), hashlib.sha256).hexdigest()
    return hmac.compare_digest(signature.replace("sha256=", ""), expected)


def _normalize_payload(payload: Dict[str, Any], source: str) -> Dict[str, Any]:
    if source == "pwa":
        return {
            "source": "pwa",
            "user_id": payload["userId"],
            "language": payload.get("language", "auto"),
            "text": payload.get("text"),
            "audio_url": payload.get("audioUrl"),
        }

    # WhatsApp normalization (provider-agnostic shape expected by downstream services).
    message = payload.get("message", {})
    return {
        "source": "whatsapp",
        "user_id": payload.get("from"),
        "language": payload.get("language", "auto"),
        "text": message.get("text"),
        "audio_url": message.get("audioUrl"),
    }


def _idempotency_key(headers: Dict[str, str], payload: Dict[str, Any]) -> str:
    explicit = headers.get("x-idempotency-key") or headers.get("X-Idempotency-Key")
    if explicit:
        return explicit
    digest = hashlib.sha256(json.dumps(payload, sort_keys=True).encode("utf-8")).hexdigest()
    return f"payload-{digest}"


def _store_intake(table_name: str, request_id: str, key: str, normalized: Dict[str, Any]) -> bool:
    table = dynamodb.Table(table_name)
    now = int(time.time())

    try:
        table.put_item(
            Item={
                "pk": f"INTAKE#{key}",
                "sk": "STATE#RECEIVED",
                "requestId": request_id,
                "gsi1pk": f"USER#{normalized['user_id']}",
                "gsi1sk": f"TS#{now}",
                "source": normalized["source"],
                "language": normalized["language"],
                "text": normalized.get("text"),
                "audioUrl": normalized.get("audio_url"),
                "createdAt": now,
                "ttl": now + 60 * 60 * 24 * 30,
            },
            ConditionExpression="attribute_not_exists(pk)",
        )
        return True
    except ClientError as exc:
        if exc.response["Error"]["Code"] == "ConditionalCheckFailedException":
            return False
        raise


def _publish_workflow(queue_url: str, request_id: str, normalized: Dict[str, Any]) -> None:
    sqs.send_message(
        QueueUrl=queue_url,
        MessageBody=json.dumps({"requestId": request_id, "payload": normalized}),
        MessageAttributes={
            "source": {"StringValue": normalized["source"], "DataType": "String"},
            "language": {"StringValue": normalized["language"], "DataType": "String"},
        },
    )


def lambda_handler(event: Dict[str, Any], _context: Optional[Any]) -> Dict[str, Any]:
    cfg = Config.from_env()
    headers = event.get("headers") or {}
    raw_body = _read_body(event)

    if not _verify_signature(headers, raw_body, cfg.webhook_secret):
        return _json_response(401, {"error": "invalid_signature"})

    try:
        payload = json.loads(raw_body or "{}")
    except json.JSONDecodeError:
        return _json_response(400, {"error": "invalid_json"})

    path = event.get("rawPath", "")
    source = "pwa" if path.endswith("/pwa/intake") else "whatsapp"

    try:
        normalized = _normalize_payload(payload, source)
    except KeyError as exc:
        return _json_response(400, {"error": f"missing_field_{exc.args[0]}"})

    if not normalized.get("text") and not normalized.get("audio_url"):
        return _json_response(400, {"error": "text_or_audio_required"})

    idem_key = _idempotency_key(headers, normalized)
    request_id = str(uuid.uuid4())
    is_new = _store_intake(cfg.grievances_table, request_id, idem_key, normalized)

    if is_new:
        _publish_workflow(cfg.workflow_queue_url, request_id, normalized)

    return _json_response(
        202,
        {
            "requestId": request_id if is_new else None,
            "status": "accepted",
            "deduplicated": not is_new,
        },
    )
