# GrievanceFlow Architecture

This document provides system architecture views for GrievanceFlow using context, container, component, and runtime sequence perspectives.

## 1) Context View

```mermaid
flowchart LR
  citizen[Citizen] --> nyay[GrievanceFlow Platform]
  gro[GRO Officer] --> nyay
  admin[Nodal Administrator] --> nyay
  nyay --> cpgrams[CPGRAMS or State Portal]
  nyay --> awsai[AWS AI Services]
  nyay --> siem[SIEM Platform]
```

## 2) Container View

```mermaid
flowchart LR
  subgraph edge [Edge]
    whatsapp[WhatsApp Business API]
    pwa[Citizen PWA]
    adminui[Admin Dashboard]
  end

  subgraph api [API and Orchestration]
    apigw[API Gateway]
    intake[intake-api Lambda]
    worker[pipeline-worker Lambda]
    workflow[workflow-api Lambda]
    analytics[analytics-api Lambda]
    external[external-integration Lambda]
  end

  subgraph ai [AI Pipeline]
    aio[ai-orchestrator Lambda]
    dedup[dedup-engine Lambda]
    rag[rag-resolver Lambda]
    transcribe[Amazon Transcribe]
    translate[Amazon Translate]
    comprehend[Amazon Comprehend]
    bedrock[Bedrock Knowledge Bases and Models]
  end

  subgraph data [Data and Messaging]
    sqs[SQS Workflow Queue]
    ddb[DynamoDB Grievances]
    s3raw[S3 Raw Media]
    s3kb[S3 Knowledge Base]
    sns[SNS Notifications]
  end

  subgraph secobs [Security and Observability]
    waf[AWS WAF]
    cwl[CloudWatch Logs]
    xray[AWS X-Ray]
    trail[CloudTrail]
    guardduty[GuardDuty]
    securityhub[Security Hub]
    firehose[Kinesis Firehose]
  end

  whatsapp --> apigw
  pwa --> apigw
  adminui --> apigw
  apigw --> waf --> intake
  apigw --> workflow
  apigw --> analytics
  intake --> sqs --> worker
  worker --> aio
  worker --> dedup
  worker --> rag
  worker --> workflow
  workflow --> ddb
  analytics --> ddb
  worker --> ddb
  worker --> external
  external --> cpgrams[CPGRAMS or State Adapter]
  aio --> transcribe
  aio --> translate
  aio --> comprehend
  rag --> bedrock
  aio --> s3raw
  rag --> s3kb
  worker --> sns
  apigw --> cwl
  intake --> cwl
  workflow --> cwl
  analytics --> cwl
  worker --> xray
  cwl --> firehose
```

## 3) Component View (Pipeline Worker)

```mermaid
flowchart TD
  msg[SQS Message] --> parse[Parse and Validate Payload]
  parse --> invokeAI[Invoke ai-orchestrator]
  invokeAI --> findOpenCases[Fetch Similar Open Cases]
  findOpenCases --> invokeDedup[Invoke dedup-engine]
  invokeDedup --> tierDecision{Tier 1 Eligible?}
  tierDecision -->|Yes| invokeRag[Invoke rag-resolver]
  tierDecision -->|No| buildTicket[Build Tier 2 Ticket]
  invokeRag --> buildTicket
  buildTicket --> upsertWorkflow[Create or Update Ticket via workflow-api]
  upsertWorkflow --> persistFields[Persist cluster and normalized fields in DynamoDB]
  persistFields --> done[Done]
```

## 4) Sequence: Citizen Intake to Resolution

```mermaid
sequenceDiagram
  participant C as Citizen
  participant A as API Gateway
  participant I as intake-api
  participant Q as SQS
  participant W as pipeline-worker
  participant O as ai-orchestrator
  participant D as dedup-engine
  participant R as rag-resolver
  participant F as workflow-api
  participant DB as DynamoDB

  C->>A: Submit voice or text grievance
  A->>I: HTTP event
  I->>DB: Store idempotent intake record
  I->>Q: Enqueue workflow task
  Q->>W: Deliver message
  W->>O: Normalize and classify
  O-->>W: category, urgency, entities
  W->>D: Compare against open tickets
  D-->>W: cluster decision
  alt Tier 1 informational
    W->>R: Retrieve and generate response
    R-->>W: citation-backed response
  else Tier 2 adjudication
    W-->>W: pre-draft escalation context
  end
  W->>F: Create or update ticket
  F->>DB: Persist workflow state
  F-->>W: ticket status
```

## 5) Sequence: Officer Workflow

```mermaid
sequenceDiagram
  participant G as GRO Officer
  participant UI as Admin Dashboard
  participant A as API Gateway
  participant F as workflow-api
  participant DB as DynamoDB
  participant E as external-integration
  participant P as CPGRAMS State Adapter

  G->>UI: Open queue and review ticket
  UI->>A: GET queue and ticket state
  A->>F: Query open tickets
  F->>DB: Read queue data
  DB-->>F: Ticket list
  F-->>UI: Queue response
  G->>UI: Approve or escalate action
  UI->>A: POST officer action
  A->>F: Apply workflow transition
  F->>DB: Update status and SLA state
  F->>E: Send downstream sync payload
  E->>P: Push API or fallback export
  P-->>E: Ack or failure
```

## 6) Security Architecture Highlights

- Per-service Lambda IAM roles with least-privilege policies.
- API perimeter hardening using WAF managed rules and rate limits.
- Optional mandatory JWT for non-public routes.
- End-to-end audit coverage with CloudTrail and AWS Config.
- Threat detection with GuardDuty and Security Hub.
- Centralized security log exports through Firehose hooks.

## 7) DR Architecture Highlights

- Optional cross-region S3 replication scaffolding.
- Optional DynamoDB replica region configuration.
- DR provider alias and region-specific KMS assets.
- Feature toggles to progressively enable DR in staging or production.
