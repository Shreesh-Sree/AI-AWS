param(
  [string]$Environment = "dev",
  [string]$AwsRegion = "ap-south-1"
)

$ErrorActionPreference = "Stop"

Write-Host "Starting GrievanceFlow full deployment for environment: $Environment"

./scripts/preflight-check.ps1

Push-Location "infra/terraform"
try {
  terraform init
  terraform plan -var-file="envs/$Environment.tfvars" -var="aws_region=$AwsRegion" -out="tfplan-$Environment"
  terraform apply -auto-approve "tfplan-$Environment"
  $apiEndpoint = terraform output -raw api_endpoint
} finally {
  Pop-Location
}

Write-Host "Building and publishing dashboard with API base: $apiEndpoint"
Set-Content -Path "apps/admin-dashboard/.env" -Value "VITE_API_BASE=$apiEndpoint"
./scripts/deploy-frontend.ps1 -Environment $Environment

Write-Host "Deployment complete."
