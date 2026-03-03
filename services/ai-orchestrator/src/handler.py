import json
import os
import re
from dataclasses import dataclass
from typing import Any, Dict, List, Tuple

import boto3

transcribe = boto3.client("transcribe")
translate = boto3.client("translate")
comprehend = boto3.client("comprehend")
s3 = boto3.client("s3")


@dataclass
class AiConfig:
    default_language: str
    category_default: str
    urgent_keywords: List[str]

    @staticmethod
    def from_env() -> "AiConfig":
        raw = os.environ.get("URGENT_KEYWORDS", "fire,injury,hospital,collapse,attack,emergency")
        return AiConfig(
            default_language=os.environ.get("DEFAULT_LANGUAGE", "en"),
            category_default=os.environ.get("CATEGORY_DEFAULT", "general.grievance"),
            urgent_keywords=[k.strip().lower() for k in raw.split(",") if k.strip()],
        )


def _parse_s3_url(url: str) -> Tuple[str, str]:
    if not url.startswith("s3://"):
        raise ValueError("audioUrl must be an s3:// URL")
    raw = url.replace("s3://", "", 1)
    bucket, key = raw.split("/", 1)
    return bucket, key


def _transcribe_text(audio_url: str, source_language: str) -> str:
    # In production, this should start async Transcribe jobs and poll/subscribe.
    # For Lambda orchestration in workflow chains, we use a deterministic placeholder.
    bucket, key = _parse_s3_url(audio_url)
    obj = s3.get_object(Bucket=bucket, Key=key)
    # Upstream may include transcript fallback in S3 object metadata.
    transcript_hint = obj["Metadata"].get("transcript-hint", "")
    if transcript_hint:
        return transcript_hint
    return f"audio_received_{source_language}"


def _translate_text(text: str, source_lang: str, target_lang: str) -> str:
    if source_lang == target_lang:
        return text
    response = translate.translate_text(
        Text=text,
        SourceLanguageCode=source_lang if source_lang != "auto" else "auto",
        TargetLanguageCode=target_lang,
    )
    return response["TranslatedText"]


def _extract_entities_and_sentiment(text_en: str) -> Dict[str, Any]:
    entities = comprehend.detect_entities(Text=text_en, LanguageCode="en")
    sentiment = comprehend.detect_sentiment(Text=text_en, LanguageCode="en")

    return {
        "entities": entities.get("Entities", []),
        "sentiment": sentiment.get("Sentiment", "NEUTRAL"),
        "sentimentScore": sentiment.get("SentimentScore", {}),
    }


def _map_taxonomy(text_en: str, entities: List[Dict[str, Any]], default_category: str) -> str:
    text_low = text_en.lower()
    if any(word in text_low for word in ["power", "electricity", "transformer", "outage"]):
        return "utilities.electricity.outage"
    if any(word in text_low for word in ["ration", "pds", "food card"]):
        return "welfare.public_distribution"
    if any(word in text_low for word in ["pm kisan", "kisan", "subsidy"]):
        return "welfare.pm_kisan.payment_delay"

    org_entities = [e["Text"].lower() for e in entities if e.get("Type") == "ORGANIZATION"]
    if "epfo" in org_entities:
        return "employment.epfo.claim_status"

    return default_category


def _urgency_score(text_en: str, sentiment: str, urgent_keywords: List[str]) -> Dict[str, Any]:
    low_text = text_en.lower()
    keyword_hits = [k for k in urgent_keywords if re.search(rf"\b{re.escape(k)}\b", low_text)]
    score = min(1.0, len(keyword_hits) * 0.2 + (0.2 if sentiment in {"NEGATIVE", "MIXED"} else 0.0))
    return {
        "score": round(score, 2),
        "isUrgent": score >= 0.6,
        "keywordHits": keyword_hits,
    }


def lambda_handler(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    cfg = AiConfig.from_env()
    payload = event.get("payload", {})
    source_lang = payload.get("language", "auto")
    text = payload.get("text", "")
    audio_url = payload.get("audio_url")

    if not text and audio_url:
        text = _transcribe_text(audio_url, source_lang)

    translated_en = _translate_text(text, source_lang, cfg.default_language)
    nlp = _extract_entities_and_sentiment(translated_en)
    category = _map_taxonomy(translated_en, nlp["entities"], cfg.category_default)
    urgency = _urgency_score(translated_en, nlp["sentiment"], cfg.urgent_keywords)

    return {
        "requestId": event.get("requestId"),
        "source": payload.get("source"),
        "userId": payload.get("user_id"),
        "originalLanguage": source_lang,
        "normalizedText": translated_en,
        "category": category,
        "entities": nlp["entities"],
        "sentiment": nlp["sentiment"],
        "sentimentScore": nlp["sentimentScore"],
        "urgency": urgency,
        "route": "PRIORITY" if urgency["isUrgent"] else "STANDARD",
    }


if __name__ == "__main__":
    sample = {
        "requestId": "req-1",
        "payload": {
            "source": "whatsapp",
            "user_id": "919999999999",
            "language": "hi",
            "text": "मेरे इलाके में बिजली नहीं है",
        },
    }
    print(json.dumps(lambda_handler(sample, None), indent=2))
