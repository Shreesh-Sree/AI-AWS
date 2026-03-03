import json
import os
from dataclasses import dataclass
from typing import Any, Dict, List

import boto3

bedrock_agent_runtime = boto3.client("bedrock-agent-runtime")
translate = boto3.client("translate")


@dataclass
class RagConfig:
    kb_id: str
    model_arn: str
    min_citations: int
    confidence_threshold: float

    @staticmethod
    def from_env() -> "RagConfig":
        return RagConfig(
            kb_id=os.environ["BEDROCK_KB_ID"],
            model_arn=os.environ["BEDROCK_MODEL_ARN"],
            min_citations=int(os.environ.get("MIN_CITATIONS", "1")),
            confidence_threshold=float(os.environ.get("RAG_CONFIDENCE_THRESHOLD", "0.75")),
        )


SYSTEM_PROMPT = """You are GrievanceFlow civic assistant.
Rules:
1) Answer only from retrieved government sources.
2) If retrieval is insufficient, abstain with the tag ABSTAIN.
3) Include policy citations for each material claim.
4) Do not provide legal or political opinions.
"""


def _retrieve_and_generate(
    cfg: RagConfig,
    query: str,
    metadata_filters: Dict[str, str],
) -> Dict[str, Any]:
    retrieval_filter = {"equals": {"key": "state", "value": metadata_filters.get("state", "ALL")}}
    return bedrock_agent_runtime.retrieve_and_generate(
        input={"text": query},
        retrieveAndGenerateConfiguration={
            "type": "KNOWLEDGE_BASE",
            "knowledgeBaseConfiguration": {
                "knowledgeBaseId": cfg.kb_id,
                "modelArn": cfg.model_arn,
                "retrievalConfiguration": {
                    "vectorSearchConfiguration": {
                        "numberOfResults": 5,
                        "filter": retrieval_filter,
                    }
                },
                "generationConfiguration": {
                    "promptTemplate": {
                        "textPromptTemplate": SYSTEM_PROMPT + "\n\nQuestion: $query$\nAnswer:"
                    }
                },
            },
        },
    )


def _extract_citations(result: Dict[str, Any]) -> List[Dict[str, str]]:
    out = []
    citations = result.get("citations", [])
    for citation in citations:
        refs = citation.get("retrievedReferences", [])
        for ref in refs:
            loc = ref.get("location", {})
            out.append(
                {
                    "uri": loc.get("s3Location", {}).get("uri", ""),
                    "snippet": ref.get("content", {}).get("text", "")[:240],
                }
            )
    return out


def lambda_handler(event: Dict[str, Any], _context: Any) -> Dict[str, Any]:
    cfg = RagConfig.from_env()
    query = event["normalizedText"]
    metadata_filters = {
        "state": event.get("state", "ALL"),
        "category": event.get("category", "general.grievance"),
    }
    lang = event.get("originalLanguage", "en")

    result = _retrieve_and_generate(cfg, query, metadata_filters)
    output_text = result.get("output", {}).get("text", "")
    citations = _extract_citations(result)

    if "ABSTAIN" in output_text.upper() or len(citations) < cfg.min_citations:
        return {
            "resolutionType": "ESCALATE_TIER2",
            "reason": "insufficient_grounding",
            "draftResponseEn": None,
            "citations": citations,
            "confidence": 0.0,
        }

    translated = output_text
    if lang != "en":
        translated = translate.translate_text(
            Text=output_text, SourceLanguageCode="en", TargetLanguageCode=lang
        )["TranslatedText"]

    return {
        "resolutionType": "AUTO_RESOLVED_TIER1",
        "draftResponseEn": output_text,
        "responseLocalized": translated,
        "citations": citations,
        "confidence": min(1.0, len(citations) / 3),
    }


if __name__ == "__main__":
    demo = {
        "normalizedText": "How do I check PM Kisan installment status?",
        "originalLanguage": "en",
        "state": "TamilNadu",
        "category": "welfare.pm_kisan.payment_delay",
    }
    print(json.dumps(lambda_handler(demo, None), indent=2))
