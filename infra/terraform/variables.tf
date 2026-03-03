variable "aws_region" {
  description = "AWS region for deployment."
  type        = string
  default     = "ap-south-1"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of dev, staging, or prod."
  }
}

variable "project_name" {
  description = "Project name prefix."
  type        = string
  default     = "grievanceflow"
}

variable "kms_deletion_window_days" {
  description = "KMS key deletion window in days."
  type        = number
  default     = 30
}

variable "allowed_webhook_cidrs" {
  description = "Allowed CIDRs for webhook ingress."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "tags" {
  description = "Additional tags."
  type        = map(string)
  default     = {}
}

variable "webhook_secret" {
  description = "Shared HMAC secret for webhook signature verification."
  type        = string
  sensitive   = true
  default     = ""
}

variable "cpgrams_endpoint" {
  description = "CPGRAMS/state adapter endpoint URL."
  type        = string
  default     = ""
}

variable "bedrock_kb_id" {
  description = "Amazon Bedrock Knowledge Base ID."
  type        = string
  default     = ""
}

variable "bedrock_model_arn" {
  description = "Bedrock model ARN for RAG generation."
  type        = string
  default     = ""
}

variable "dashboard_api_base" {
  description = "Public API base URL for dashboard env injection."
  type        = string
  default     = ""
}

variable "admin_jwt_issuer" {
  description = "Optional JWT issuer for admin API routes."
  type        = string
  default     = ""
}

variable "admin_jwt_audience" {
  description = "Optional JWT audience for admin API routes."
  type        = list(string)
  default     = []
}

variable "alarm_email" {
  description = "Email recipient for CloudWatch alarm notifications."
  type        = string
  default     = ""
}

variable "api_throttle_burst_limit" {
  description = "HTTP API stage burst limit."
  type        = number
  default     = 200
}

variable "api_throttle_rate_limit" {
  description = "HTTP API stage steady-state request rate."
  type        = number
  default     = 100
}

variable "jwt_mandatory_mode" {
  description = "When true, fail terraform if admin JWT issuer/audience are unset."
  type        = bool
  default     = false
}

variable "dr_enabled" {
  description = "Enable multi-region DR scaffolding resources."
  type        = bool
  default     = false
}

variable "dr_region" {
  description = "Secondary AWS region for DR."
  type        = string
  default     = "ap-south-2"
}

variable "otel_enabled" {
  description = "Enable OpenTelemetry hooks for Lambda runtimes."
  type        = bool
  default     = false
}

variable "otel_layer_arn" {
  description = "Lambda layer ARN for OpenTelemetry/ADOT instrumentation."
  type        = string
  default     = ""
}

variable "otel_collector_endpoint" {
  description = "OTLP collector endpoint for centralized telemetry."
  type        = string
  default     = ""
}

variable "siem_export_enabled" {
  description = "Enable centralized SIEM log export hooks."
  type        = bool
  default     = false
}
