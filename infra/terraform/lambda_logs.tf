resource "aws_cloudwatch_log_group" "intake_lambda" {
  name              = "/aws/lambda/${local.prefix}-intake-api"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}

resource "aws_cloudwatch_log_group" "workflow_lambda" {
  name              = "/aws/lambda/${local.prefix}-workflow-api"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}

resource "aws_cloudwatch_log_group" "analytics_lambda" {
  name              = "/aws/lambda/${local.prefix}-analytics-api"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}

resource "aws_cloudwatch_log_group" "ai_lambda" {
  name              = "/aws/lambda/${local.prefix}-ai-orchestrator"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}

resource "aws_cloudwatch_log_group" "dedup_lambda" {
  name              = "/aws/lambda/${local.prefix}-dedup-engine"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}

resource "aws_cloudwatch_log_group" "rag_lambda" {
  name              = "/aws/lambda/${local.prefix}-rag-resolver"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}

resource "aws_cloudwatch_log_group" "external_lambda" {
  name              = "/aws/lambda/${local.prefix}-external-integration"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}

resource "aws_cloudwatch_log_group" "pipeline_worker_lambda" {
  name              = "/aws/lambda/${local.prefix}-pipeline-worker"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.platform.arn
}
