# One-time setup: the S3 bucket that stores Terraform's state for infra/.
#
# Run this once, with local state, before anything in infra/:
#   terraform init
#   terraform apply
# Then copy the printed bucket name into infra/backend.hcl.
#
# This folder's own state (terraform.tfstate) stays on your PC. It only tracks
# this one bucket, so losing it is harmless: the bucket keeps existing.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "region" {
  description = "AWS region. Use the same one as infra/."
  type        = string
  default     = "us-east-1"
}

provider "aws" {
  region = var.region

  default_tags {
    tags = { Project = "cloudlore", ManagedBy = "terraform" }
  }
}

resource "aws_s3_bucket" "tfstate" {
  bucket_prefix = "cloudlore-tfstate-"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "state_bucket" {
  description = "Put this in infra/backend.hcl as `bucket`."
  value       = aws_s3_bucket.tfstate.id
}

output "region" {
  value = var.region
}
