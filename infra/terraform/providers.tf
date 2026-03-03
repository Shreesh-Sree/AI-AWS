provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge(
      {
        Project     = "GrievanceFlow"
        Environment = var.environment
        ManagedBy   = "Terraform"
      },
      var.tags
    )
  }
}

provider "aws" {
  alias  = "dr"
  region = var.dr_region

  default_tags {
    tags = merge(
      {
        Project     = "GrievanceFlow"
        Environment = var.environment
        ManagedBy   = "Terraform"
        RegionRole  = "dr"
      },
      var.tags
    )
  }
}
