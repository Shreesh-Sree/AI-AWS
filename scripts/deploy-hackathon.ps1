param(
  [string]$AwsRegion = "ap-south-1"
)

$ErrorActionPreference = "Stop"

Write-Host "Running preflight checks..."
./scripts/preflight-check.ps1

Write-Host "Deploying GrievanceFlow in hackathon mode..."
Push-Location "infra/terraform"
try {
  terraform init
  terraform plan -var-file="envs/hackathon.tfvars" -var="aws_region=$AwsRegion" -out=tfplan-hackathon
  terraform apply -auto-approve tfplan-hackathon
  $apiEndpoint = terraform output -raw api_endpoint
} finally {
  Pop-Location
}

Write-Host "Building and publishing dashboard..."
Set-Content -Path "apps/admin-dashboard/.env" -Value "VITE_API_BASE=$apiEndpoint"
./scripts/deploy-frontend.ps1 -Environment "dev"

Write-Host "Hackathon deployment complete."
Write-Host "API endpoint: $apiEndpoint"
