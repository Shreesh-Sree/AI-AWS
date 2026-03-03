# Bedrock Guardrails Baseline

## Objective

Constrain GrievanceFlow responses to verified civic and scheme guidance only.

## Guardrail policy

- Block non-civic topics and free-form legal advice.
- Block harmful or abusive language in generated output.
- Deny responses that lack grounding context from the approved knowledge base.
- Require abstain behavior for unknown/insufficient retrieval contexts.

## Prompt policy

- Enforce citation-required responses.
- Explicitly disallow content not present in retrieved documents.
- Enforce minimal response template:
  - Answer
  - Source citations
  - Next official action (if applicable)

## Runtime policy checks

- If `citations.count < 1`, force escalation to Tier-2.
- If confidence score < configured threshold, force escalation to Tier-2.
- Log guardrail blocks to audit stream for monthly governance review.
