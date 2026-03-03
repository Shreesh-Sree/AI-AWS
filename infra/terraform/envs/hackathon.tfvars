environment = "dev"
project_name = "grievanceflow-hackathon"
aws_region  = "ap-south-1"

# Required inputs
webhook_secret = "CHANGE_ME_HACKATHON_SECRET"
bedrock_kb_id = ""
bedrock_model_arn = ""

# Optional integrations
cpgrams_endpoint = ""
alarm_email = ""

# Cost controls and lightweight security mode for 48-hour demo
api_throttle_burst_limit = 30
api_throttle_rate_limit = 15
jwt_mandatory_mode = false
admin_jwt_issuer = ""
admin_jwt_audience = []
dr_enabled = false
dr_region = "ap-south-2"
otel_enabled = false
otel_layer_arn = ""
otel_collector_endpoint = ""
siem_export_enabled = false

tags = {
  Owner = "GrievanceFlowHackathon"
  Mode  = "Hackathon"
}
