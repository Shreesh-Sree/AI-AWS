param(
  [string]$AwsRegion = "ap-south-1"
)

$ErrorActionPreference = "Stop"

Write-Host "Deploying GrievanceFlow dev infrastructure..."

Push-Location "infra/terraform"
try {
  terraform init
  terraform plan -var-file="envs/dev.tfvars" -var="aws_region=$AwsRegion" -out=tfplan-dev
  terraform apply -auto-approve tfplan-dev
} finally {
  Pop-Location
}

Write-Host "Deployment completed. Fetch outputs via: terraform -chdir=infra/terraform output"
