$ErrorActionPreference = "Stop"

function Check-Cmd($name) {
  $cmd = Get-Command $name -ErrorAction SilentlyContinue
  if (-not $cmd) {
    throw "$name is not installed or not in PATH."
  }
  Write-Host "$name: OK"
}

Write-Host "Running deployment preflight checks..."

Check-Cmd "aws"
Check-Cmd "terraform"
Check-Cmd "npm"

aws sts get-caller-identity | Out-Null
Write-Host "AWS auth: OK"

if (-not (Test-Path "infra/terraform/envs/dev.tfvars")) {
  throw "Missing infra/terraform/envs/dev.tfvars"
}

Write-Host "Preflight checks passed."
