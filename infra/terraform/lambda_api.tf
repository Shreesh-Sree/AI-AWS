locals {
  intake_src_path       = "${path.module}/../../services/intake-api/src"
  workflow_src_path     = "${path.module}/../../services/workflow-api/src"
  analytics_src_path    = "${path.module}/../../services/analytics-pipeline/src"
  ai_src_path           = "${path.module}/../../services/ai-orchestrator/src"
  dedup_src_path        = "${path.module}/../../services/dedup-engine/src"
  rag_src_path          = "${path.module}/../../services/ai-orchestrator/src"
  external_src_path     = "${path.module}/../../services/external-integration/src"
  pipeline_worker_path  = "${path.module}/../../services/pipeline-worker/src"
  jwt_enabled           = var.admin_jwt_issuer != "" && length(var.admin_jwt_audience) > 0
  otel_env = var.otel_enabled ? {
    AWS_LAMBDA_EXEC_WRAPPER = "/opt/otel-handler"
    OTEL_SERVICE_NAME       = "grievanceflow"
    OTEL_EXPORTER_OTLP_ENDPOINT = var.otel_collector_endpoint
    OTEL_TRACES_EXPORTER    = "otlp"
    OTEL_METRICS_EXPORTER   = "otlp"
  } : {}
}

check "jwt_mandatory_requires_config" {
  assert {
    condition     = !var.jwt_mandatory_mode || local.jwt_enabled
    error_message = "JWT mandatory mode is enabled, but admin_jwt_issuer/audience are not configured."
  }
}

resource "aws_secretsmanager_secret" "webhook_secret" {
  name = "${local.prefix}/webhook-secret"
}

resource "aws_secretsmanager_secret_version" "webhook_secret" {
  secret_id     = aws_secretsmanager_secret.webhook_secret.id
  secret_string = var.webhook_secret
}

data "archive_file" "intake_zip" {
  type        = "zip"
  source_dir  = local.intake_src_path
  output_path = "${path.module}/intake.zip"
}

data "archive_file" "workflow_zip" {
  type        = "zip"
  source_dir  = local.workflow_src_path
  output_path = "${path.module}/workflow.zip"
}

data "archive_file" "analytics_zip" {
  type        = "zip"
  source_dir  = local.analytics_src_path
  output_path = "${path.module}/analytics.zip"
}

data "archive_file" "ai_zip" {
  type        = "zip"
  source_dir  = local.ai_src_path
  output_path = "${path.module}/ai_orchestrator.zip"
}

data "archive_file" "dedup_zip" {
  type        = "zip"
  source_dir  = local.dedup_src_path
  output_path = "${path.module}/dedup.zip"
}

data "archive_file" "rag_zip" {
  type        = "zip"
  source_dir  = local.rag_src_path
  output_path = "${path.module}/rag_resolver.zip"
}

data "archive_file" "external_zip" {
  type        = "zip"
  source_dir  = local.external_src_path
  output_path = "${path.module}/external_integration.zip"
}

data "archive_file" "pipeline_worker_zip" {
  type        = "zip"
  source_dir  = local.pipeline_worker_path
  output_path = "${path.module}/pipeline_worker.zip"
}

resource "aws_lambda_function" "intake_api" {
  function_name    = "${local.prefix}-intake-api"
  role             = aws_iam_role.lambda["intake"].arn
  runtime          = "python3.11"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.intake_zip.output_path
  source_code_hash = data.archive_file.intake_zip.output_base64sha256
  timeout          = 15
  memory_size      = 512

  environment {
    variables = merge({
      GRIEVANCES_TABLE   = aws_dynamodb_table.grievances.name
      WORKFLOW_QUEUE_URL = aws_sqs_queue.workflow.id
      WEBHOOK_SECRET     = var.webhook_secret
      WEBHOOK_SECRET_ARN = aws_secretsmanager_secret.webhook_secret.arn
    }, local.otel_env)
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.intake_lambda]
}

resource "aws_lambda_function" "workflow_api" {
  function_name    = "${local.prefix}-workflow-api"
  role             = aws_iam_role.lambda["workflow"].arn
  runtime          = "python3.11"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.workflow_zip.output_path
  source_code_hash = data.archive_file.workflow_zip.output_base64sha256
  timeout          = 20
  memory_size      = 512

  environment {
    variables = merge({
      GRIEVANCES_TABLE = aws_dynamodb_table.grievances.name
      DEFAULT_SLA_HOURS = "48"
    }, local.otel_env)
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.workflow_lambda]
}

resource "aws_lambda_function" "analytics_api" {
  function_name    = "${local.prefix}-analytics-api"
  role             = aws_iam_role.lambda["analytics"].arn
  runtime          = "python3.11"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.analytics_zip.output_path
  source_code_hash = data.archive_file.analytics_zip.output_base64sha256
  timeout          = 20
  memory_size      = 512

  environment {
    variables = merge({
      ALERT_TOPIC_ARN = aws_sns_topic.notifications.arn
      GRIEVANCES_TABLE = aws_dynamodb_table.grievances.name
    }, local.otel_env)
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.analytics_lambda]
}

resource "aws_lambda_function" "ai_orchestrator" {
  function_name    = "${local.prefix}-ai-orchestrator"
  role             = aws_iam_role.lambda["ai_orchestrator"].arn
  runtime          = "python3.11"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.ai_zip.output_path
  source_code_hash = data.archive_file.ai_zip.output_base64sha256
  timeout          = 30
  memory_size      = 1024

  environment {
    variables = merge({
      DEFAULT_LANGUAGE = "en"
      CATEGORY_DEFAULT = "general.grievance"
    }, local.otel_env)
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.ai_lambda]
}

resource "aws_lambda_function" "dedup_engine" {
  function_name    = "${local.prefix}-dedup-engine"
  role             = aws_iam_role.lambda["dedup"].arn
  runtime          = "python3.11"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.dedup_zip.output_path
  source_code_hash = data.archive_file.dedup_zip.output_base64sha256
  timeout          = 20
  memory_size      = 512

  environment {
    variables = local.otel_env
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.dedup_lambda]
}

resource "aws_lambda_function" "rag_resolver" {
  function_name    = "${local.prefix}-rag-resolver"
  role             = aws_iam_role.lambda["rag"].arn
  runtime          = "python3.11"
  handler          = "rag_resolver.lambda_handler"
  filename         = data.archive_file.rag_zip.output_path
  source_code_hash = data.archive_file.rag_zip.output_base64sha256
  timeout          = 30
  memory_size      = 1024

  environment {
    variables = merge({
      BEDROCK_KB_ID      = var.bedrock_kb_id
      BEDROCK_MODEL_ARN  = var.bedrock_model_arn
      MIN_CITATIONS      = "1"
      RAG_CONFIDENCE_THRESHOLD = "0.75"
    }, local.otel_env)
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.rag_lambda]
}

resource "aws_lambda_function" "external_integration" {
  function_name    = "${local.prefix}-external-integration"
  role             = aws_iam_role.lambda["external_integration"].arn
  runtime          = "python3.11"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.external_zip.output_path
  source_code_hash = data.archive_file.external_zip.output_base64sha256
  timeout          = 30
  memory_size      = 512

  environment {
    variables = merge({
      GRIEVANCES_TABLE        = aws_dynamodb_table.grievances.name
      FALLBACK_BUCKET         = aws_s3_bucket.audit_exports.bucket
      CPGRAMS_ENDPOINT        = var.cpgrams_endpoint
      OUTBOUND_TIMEOUT_SECONDS = "10"
    }, local.otel_env)
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.external_lambda]
}

resource "aws_lambda_function" "pipeline_worker" {
  function_name    = "${local.prefix}-pipeline-worker"
  role             = aws_iam_role.lambda["pipeline_worker"].arn
  runtime          = "python3.11"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.pipeline_worker_zip.output_path
  source_code_hash = data.archive_file.pipeline_worker_zip.output_base64sha256
  timeout          = 60
  memory_size      = 1024

  environment {
    variables = merge({
      GRIEVANCES_TABLE         = aws_dynamodb_table.grievances.name
      AI_ORCHESTRATOR_FUNCTION = aws_lambda_function.ai_orchestrator.function_name
      DEDUP_FUNCTION           = aws_lambda_function.dedup_engine.function_name
      RAG_FUNCTION             = aws_lambda_function.rag_resolver.function_name
      WORKFLOW_API_FUNCTION    = aws_lambda_function.workflow_api.function_name
    }, local.otel_env)
  }

  layers = var.otel_enabled && var.otel_layer_arn != "" ? [var.otel_layer_arn] : []

  tracing_config {
    mode = "Active"
  }

  depends_on = [aws_cloudwatch_log_group.pipeline_worker_lambda]
}

resource "aws_apigatewayv2_authorizer" "admin_jwt" {
  count            = local.jwt_enabled ? 1 : 0
  api_id           = aws_apigatewayv2_api.http_api.id
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]
  name             = "${local.prefix}-admin-jwt"

  jwt_configuration {
    issuer   = var.admin_jwt_issuer
    audience = var.admin_jwt_audience
  }
}

resource "aws_lambda_event_source_mapping" "workflow_consumer" {
  event_source_arn = aws_sqs_queue.workflow.arn
  function_name    = aws_lambda_function.pipeline_worker.arn
  batch_size       = 10
}

resource "aws_apigatewayv2_integration" "intake" {
  api_id                 = aws_apigatewayv2_api.http_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.intake_api.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_integration" "workflow" {
  api_id                 = aws_apigatewayv2_api.http_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.workflow_api.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_integration" "analytics" {
  api_id                 = aws_apigatewayv2_api.http_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.analytics_api.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "whatsapp_webhook" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "POST /webhooks/whatsapp"
  target    = "integrations/${aws_apigatewayv2_integration.intake.id}"
}

resource "aws_apigatewayv2_route" "pwa_intake" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "POST /pwa/intake"
  target    = "integrations/${aws_apigatewayv2_integration.intake.id}"
}

resource "aws_apigatewayv2_route" "workflow_create_ticket" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "POST /tickets"
  target    = "integrations/${aws_apigatewayv2_integration.workflow.id}"
  authorization_type = local.jwt_enabled ? "JWT" : "NONE"
  authorizer_id      = local.jwt_enabled ? aws_apigatewayv2_authorizer.admin_jwt[0].id : null
}

resource "aws_apigatewayv2_route" "workflow_queue" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "GET /queue"
  target    = "integrations/${aws_apigatewayv2_integration.workflow.id}"
  authorization_type = local.jwt_enabled ? "JWT" : "NONE"
  authorizer_id      = local.jwt_enabled ? aws_apigatewayv2_authorizer.admin_jwt[0].id : null
}

resource "aws_apigatewayv2_route" "workflow_actions" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "POST /actions"
  target    = "integrations/${aws_apigatewayv2_integration.workflow.id}"
  authorization_type = local.jwt_enabled ? "JWT" : "NONE"
  authorizer_id      = local.jwt_enabled ? aws_apigatewayv2_authorizer.admin_jwt[0].id : null
}

resource "aws_apigatewayv2_route" "workflow_sla_check" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "GET /sla/check"
  target    = "integrations/${aws_apigatewayv2_integration.workflow.id}"
  authorization_type = local.jwt_enabled ? "JWT" : "NONE"
  authorizer_id      = local.jwt_enabled ? aws_apigatewayv2_authorizer.admin_jwt[0].id : null
}

resource "aws_apigatewayv2_route" "analytics_hotspots" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "GET /analytics/hotspots"
  target    = "integrations/${aws_apigatewayv2_integration.analytics.id}"
  authorization_type = local.jwt_enabled ? "JWT" : "NONE"
  authorizer_id      = local.jwt_enabled ? aws_apigatewayv2_authorizer.admin_jwt[0].id : null
}

resource "aws_lambda_permission" "allow_api_invoke_intake" {
  statement_id  = "AllowApiInvokeIntake"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.intake_api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}

resource "aws_lambda_permission" "allow_api_invoke_workflow" {
  statement_id  = "AllowApiInvokeWorkflow"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.workflow_api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}

resource "aws_lambda_permission" "allow_api_invoke_analytics" {
  statement_id  = "AllowApiInvokeAnalytics"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.analytics_api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}
