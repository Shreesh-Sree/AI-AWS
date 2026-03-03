param(
  [string]$AwsRegion = "ap-south-1"
)

$ErrorActionPreference = "Stop"

Write-Host "Destroying GrievanceFlow hackathon stack..."
Push-Location "infra/terraform"
try {
  terraform init
  terraform destroy -auto-approve -var-file="envs/hackathon.tfvars" -var="aws_region=$AwsRegion"
} finally {
  Pop-Location
}

Write-Host "Hackathon resources destroyed."
