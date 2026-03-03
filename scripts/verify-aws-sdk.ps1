$ErrorActionPreference = "Stop"

Write-Host "Verifying AWS SDK (boto3) in virtual environment..."

.\.venv\Scripts\python -c "import boto3; import botocore; print('boto3', boto3.__version__); print('botocore', botocore.__version__)"

Write-Host "Verifying AWS credentials..."
aws sts get-caller-identity

Write-Host "AWS SDK setup verified."
