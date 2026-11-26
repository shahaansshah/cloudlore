terraform {
  # 1.10+ is needed for S3-native state locking (use_lockfile).
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bucket name and region come from backend.hcl:
  #   terraform init -backend-config=backend.hcl
  backend "s3" {
    key          = "cloudlore/infra.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = { Project = "cloudlore", ManagedBy = "terraform" }
  }
}
