data "aws_iam_policy_document" "firehose_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["firehose.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "siem_firehose" {
  count              = var.siem_export_enabled ? 1 : 0
  name               = "${local.prefix}-siem-firehose-role"
  assume_role_policy = data.aws_iam_policy_document.firehose_assume_role.json
}

data "aws_iam_policy_document" "siem_firehose" {
  count = var.siem_export_enabled ? 1 : 0

  statement {
    effect = "Allow"
    actions = [
      "s3:AbortMultipartUpload",
      "s3:GetBucketLocation",
      "s3:GetObject",
      "s3:ListBucket",
      "s3:ListBucketMultipartUploads",
      "s3:PutObject",
    ]
    resources = [
      aws_s3_bucket.security_logs.arn,
      "${aws_s3_bucket.security_logs.arn}/*",
    ]
  }
}

resource "aws_iam_role_policy" "siem_firehose" {
  count  = var.siem_export_enabled ? 1 : 0
  role   = aws_iam_role.siem_firehose[0].id
  name   = "${local.prefix}-siem-firehose-inline"
  policy = data.aws_iam_policy_document.siem_firehose[0].json
}

resource "aws_kinesis_firehose_delivery_stream" "siem" {
  count       = var.siem_export_enabled ? 1 : 0
  name        = "${local.prefix}-siem-delivery"
  destination = "extended_s3"

  extended_s3_configuration {
    role_arn            = aws_iam_role.siem_firehose[0].arn
    bucket_arn          = aws_s3_bucket.security_logs.arn
    prefix              = "siem-logs/!{timestamp:yyyy/MM/dd}/"
    error_output_prefix = "siem-errors/!{firehose:error-output-type}/"
    buffering_size      = 5
    buffering_interval  = 300
    compression_format  = "GZIP"
  }
}

data "aws_iam_policy_document" "logs_to_firehose_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "logs_to_firehose" {
  count              = var.siem_export_enabled ? 1 : 0
  name               = "${local.prefix}-logs-to-firehose-role"
  assume_role_policy = data.aws_iam_policy_document.logs_to_firehose_assume_role.json
}

data "aws_iam_policy_document" "logs_to_firehose" {
  count = var.siem_export_enabled ? 1 : 0
  statement {
    effect = "Allow"
    actions = [
      "firehose:PutRecord",
      "firehose:PutRecordBatch",
    ]
    resources = [aws_kinesis_firehose_delivery_stream.siem[0].arn]
  }
}

resource "aws_iam_role_policy" "logs_to_firehose" {
  count  = var.siem_export_enabled ? 1 : 0
  role   = aws_iam_role.logs_to_firehose[0].id
  name   = "${local.prefix}-logs-to-firehose-inline"
  policy = data.aws_iam_policy_document.logs_to_firehose[0].json
}

locals {
  siem_log_groups = [
    aws_cloudwatch_log_group.api_access.name,
    aws_cloudwatch_log_group.intake_lambda.name,
    aws_cloudwatch_log_group.workflow_lambda.name,
    aws_cloudwatch_log_group.analytics_lambda.name,
    aws_cloudwatch_log_group.ai_lambda.name,
    aws_cloudwatch_log_group.dedup_lambda.name,
    aws_cloudwatch_log_group.rag_lambda.name,
    aws_cloudwatch_log_group.external_lambda.name,
    aws_cloudwatch_log_group.pipeline_worker_lambda.name,
  ]
}

resource "aws_cloudwatch_log_subscription_filter" "siem" {
  for_each        = var.siem_export_enabled ? toset(local.siem_log_groups) : toset([])
  name            = "${replace(each.value, "/", "-")}-siem"
  log_group_name  = each.value
  filter_pattern  = ""
  destination_arn = aws_kinesis_firehose_delivery_stream.siem[0].arn
  role_arn        = aws_iam_role.logs_to_firehose[0].arn
}
