import os
from functools import lru_cache

import boto3
from botocore.config import Config


@lru_cache(maxsize=1)
def _botocore_config() -> Config:
    # Standardized retry and timeout behavior for all AWS service clients.
    return Config(
        region_name=os.environ.get("AWS_REGION", "ap-south-1"),
        retries={"max_attempts": 5, "mode": "standard"},
        connect_timeout=3,
        read_timeout=15,
    )


def client(service_name: str):
    return boto3.client(service_name, config=_botocore_config())


def resource(service_name: str):
    return boto3.resource(service_name, config=_botocore_config())
