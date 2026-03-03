output "api_endpoint" {
  value       = aws_apigatewayv2_api.http_api.api_endpoint
  description = "Base HTTP API endpoint."
}

output "grievances_table_name" {
  value       = aws_dynamodb_table.grievances.name
  description = "DynamoDB table for grievance records."
}

output "workflow_queue_url" {
  value       = aws_sqs_queue.workflow.id
  description = "SQS queue URL for workflow messages."
}

output "raw_media_bucket" {
  value       = aws_s3_bucket.raw_media.bucket
  description = "S3 bucket for raw uploaded media."
}

output "intake_lambda_name" {
  value       = aws_lambda_function.intake_api.function_name
  description = "Lambda function name for intake API."
}

output "workflow_lambda_name" {
  value       = aws_lambda_function.workflow_api.function_name
  description = "Lambda function name for workflow API."
}

output "analytics_lambda_name" {
  value       = aws_lambda_function.analytics_api.function_name
  description = "Lambda function name for analytics API."
}

output "webhook_secret_arn" {
  value       = aws_secretsmanager_secret.webhook_secret.arn
  description = "Secrets Manager ARN for webhook secret."
  sensitive   = true
}

output "dashboard_bucket_name" {
  value       = aws_s3_bucket.dashboard.bucket
  description = "S3 bucket that stores dashboard static assets."
}

output "dashboard_cloudfront_distribution_id" {
  value       = aws_cloudfront_distribution.dashboard.id
  description = "CloudFront distribution ID for dashboard."
}

output "dashboard_url" {
  value       = "https://${aws_cloudfront_distribution.dashboard.domain_name}"
  description = "Public dashboard URL."
}

output "dr_region" {
  value       = var.dr_region
  description = "Configured DR region."
}

output "siem_firehose_name" {
  value       = var.siem_export_enabled ? aws_kinesis_firehose_delivery_stream.siem[0].name : ""
  description = "SIEM Firehose stream name when enabled."
}
