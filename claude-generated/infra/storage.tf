# Lore's durable storage. Table key schemas are copied from Epic's own example
# (contrib/aws/storage.tf at v0.13.0), which takes them from lore-aws/src/store/*.rs.
# If you upgrade Lore, compare against that file for the new release.

# -----------------------------------------------------------------------------
# S3: file content (immutable fragments)
# -----------------------------------------------------------------------------

resource "aws_s3_bucket" "fragments" {
  bucket_prefix = "${var.name}-fragments-"

  # Protects your project data from an accidental `terraform destroy`.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "fragments" {
  bucket = aws_s3_bucket.fragments.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "fragments" {
  bucket = aws_s3_bucket.fragments.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_public_access_block" "fragments" {
  bucket                  = aws_s3_bucket.fragments.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "fragments" {
  bucket = aws_s3_bucket.fragments.id

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  # Versioning keeps overwritten/deleted objects so mistakes can be undone.
  # Expire those old versions after 30 days so they don't pile up costs.
  rule {
    id     = "expire-old-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

# -----------------------------------------------------------------------------
# DynamoDB: fragment index, branch pointers, file locks
# All on-demand (pay per request): pennies at this scale.
# -----------------------------------------------------------------------------

resource "aws_dynamodb_table" "fragments" {
  name                        = "${var.name}-fragments"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = "hash"
  range_key                   = "repository_context"
  deletion_protection_enabled = true

  attribute {
    name = "hash"
    type = "B"
  }
  attribute {
    name = "repository_context"
    type = "B"
  }

  point_in_time_recovery { enabled = true }
}

resource "aws_dynamodb_table" "fragment_state" {
  name                        = "${var.name}-fragment-state"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = "hash"
  deletion_protection_enabled = true

  attribute {
    name = "hash"
    type = "B"
  }

  point_in_time_recovery { enabled = true }
}

# Branch pointers (the mutable store).
resource "aws_dynamodb_table" "mutable" {
  name                        = "${var.name}-mutable"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = "repository_id"
  range_key                   = "key"
  deletion_protection_enabled = true

  attribute {
    name = "repository_id"
    type = "B"
  }
  attribute {
    name = "key"
    type = "B"
  }

  point_in_time_recovery { enabled = true }
}

# File locks (e.g. "someone has scene.blend checked out").
resource "aws_dynamodb_table" "locks" {
  name                        = "${var.name}-locks"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = "hash"
  range_key                   = "repositoryBranch"
  deletion_protection_enabled = true

  attribute {
    name = "hash"
    type = "B"
  }
  attribute {
    name = "repositoryBranch"
    type = "B"
  }
  attribute {
    name = "ownerId"
    type = "S"
  }
  attribute {
    name = "repository"
    type = "B"
  }
  attribute {
    name = "branch"
    type = "B"
  }
  attribute {
    name = "description"
    type = "S"
  }

  global_secondary_index {
    name            = "owner-repo-branch"
    projection_type = "ALL"
    key_schema {
      attribute_name = "ownerId"
      key_type       = "HASH"
    }
    key_schema {
      attribute_name = "repositoryBranch"
      key_type       = "RANGE"
    }
  }

  global_secondary_index {
    name            = "repo-branch"
    projection_type = "ALL"
    key_schema {
      attribute_name = "repository"
      key_type       = "HASH"
    }
    key_schema {
      attribute_name = "branch"
      key_type       = "RANGE"
    }
  }

  global_secondary_index {
    name            = "repo-branch-description"
    projection_type = "ALL"
    key_schema {
      attribute_name = "repositoryBranch"
      key_type       = "HASH"
    }
    key_schema {
      attribute_name = "description"
      key_type       = "RANGE"
    }
  }

  point_in_time_recovery { enabled = true }
}
