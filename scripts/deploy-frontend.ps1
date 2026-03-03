param(
  [string]$Environment = "dev"
)

$ErrorActionPreference = "Stop"

Write-Host "Building admin dashboard..."
Push-Location "apps/admin-dashboard"
try {
  npm run build
} finally {
  Pop-Location
}

Write-Host "Resolving Terraform outputs..."
Push-Location "infra/terraform"
try {
  $bucket = terraform output -raw dashboard_bucket_name
  $distributionId = terraform output -raw dashboard_cloudfront_distribution_id
  $apiEndpoint = terraform output -raw api_endpoint
} finally {
  Pop-Location
}

Write-Host "Uploading frontend assets to s3://$bucket ..."
aws s3 sync "apps/admin-dashboard/dist" "s3://$bucket" --delete

Write-Host "Invalidating CloudFront distribution..."
aws cloudfront create-invalidation --distribution-id $distributionId --paths "/*" | Out-Null

Write-Host "Frontend deployment complete."
Write-Host "Set VITE_API_BASE to: $apiEndpoint before rebuild if API endpoint changed."
