data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

locals {
  lambda_role_names = toset([
    "intake",
    "workflow",
    "analytics",
    "ai_orchestrator",
    "dedup",
    "rag",
    "external_integration",
    "pipeline_worker",
  ])
}

resource "aws_iam_role" "lambda" {
  for_each           = local.lambda_role_names
  name               = "${local.prefix}-${each.key}-lambda-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  for_each   = aws_iam_role.lambda
  role       = each.value.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_xray" {
  for_each   = aws_iam_role.lambda
  role       = each.value.name
  policy_arn = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
}

data "aws_iam_policy_document" "intake_policy" {
  statement {
    effect = "Allow"
    actions = [
      "dynamodb:PutItem"
    ]
    resources = [aws_dynamodb_table.grievances.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "sqs:SendMessage"
    ]
    resources = [aws_sqs_queue.workflow.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue"
    ]
    resources = [aws_secretsmanager_secret.webhook_secret.arn]
  }
}

resource "aws_iam_role_policy" "intake_inline" {
  role   = aws_iam_role.lambda["intake"].id
  name   = "${local.prefix}-intake-inline"
  policy = data.aws_iam_policy_document.intake_policy.json
}

data "aws_iam_policy_document" "workflow_policy" {
  statement {
    effect = "Allow"
    actions = [
      "dynamodb:PutItem",
      "dynamodb:GetItem",
      "dynamodb:Query",
      "dynamodb:UpdateItem",
    ]
    resources = [
      aws_dynamodb_table.grievances.arn,
      "${aws_dynamodb_table.grievances.arn}/index/*",
    ]
  }
}

resource "aws_iam_role_policy" "workflow_inline" {
  role   = aws_iam_role.lambda["workflow"].id
  name   = "${local.prefix}-workflow-inline"
  policy = data.aws_iam_policy_document.workflow_policy.json
}

data "aws_iam_policy_document" "analytics_policy" {
  statement {
    effect = "Allow"
    actions = [
      "sns:Publish"
    ]
    resources = [aws_sns_topic.notifications.arn]
  }
}

resource "aws_iam_role_policy" "analytics_inline" {
  role   = aws_iam_role.lambda["analytics"].id
  name   = "${local.prefix}-analytics-inline"
  policy = data.aws_iam_policy_document.analytics_policy.json
}

data "aws_iam_policy_document" "ai_orchestrator_policy" {
  statement {
    effect = "Allow"
    actions = [
      "s3:GetObject",
    ]
    resources = ["${aws_s3_bucket.raw_media.arn}/*"]
  }

  statement {
    effect = "Allow"
    actions = [
      "translate:TranslateText",
      "comprehend:DetectEntities",
      "comprehend:DetectSentiment",
      "transcribe:StartTranscriptionJob",
      "transcribe:GetTranscriptionJob",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "ai_orchestrator_inline" {
  role   = aws_iam_role.lambda["ai_orchestrator"].id
  name   = "${local.prefix}-ai-orchestrator-inline"
  policy = data.aws_iam_policy_document.ai_orchestrator_policy.json
}

data "aws_iam_policy_document" "rag_policy" {
  statement {
    effect = "Allow"
    actions = [
      "bedrock-agent-runtime:RetrieveAndGenerate",
      "translate:TranslateText",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "rag_inline" {
  role   = aws_iam_role.lambda["rag"].id
  name   = "${local.prefix}-rag-inline"
  policy = data.aws_iam_policy_document.rag_policy.json
}

data "aws_iam_policy_document" "external_integration_policy" {
  statement {
    effect = "Allow"
    actions = [
      "dynamodb:UpdateItem",
    ]
    resources = [aws_dynamodb_table.grievances.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:PutObject",
    ]
    resources = ["${aws_s3_bucket.audit_exports.arn}/*"]
  }
}

resource "aws_iam_role_policy" "external_integration_inline" {
  role   = aws_iam_role.lambda["external_integration"].id
  name   = "${local.prefix}-external-integration-inline"
  policy = data.aws_iam_policy_document.external_integration_policy.json
}

data "aws_iam_policy_document" "pipeline_worker_policy" {
  statement {
    effect = "Allow"
    actions = [
      "lambda:InvokeFunction",
    ]
    resources = [
      aws_lambda_function.ai_orchestrator.arn,
      aws_lambda_function.dedup_engine.arn,
      aws_lambda_function.rag_resolver.arn,
      aws_lambda_function.workflow_api.arn,
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "dynamodb:Scan",
      "dynamodb:UpdateItem",
    ]
    resources = [aws_dynamodb_table.grievances.arn]
  }
}

resource "aws_iam_role_policy" "pipeline_worker_inline" {
  role   = aws_iam_role.lambda["pipeline_worker"].id
  name   = "${local.prefix}-pipeline-worker-inline"
  policy = data.aws_iam_policy_document.pipeline_worker_policy.json
}
