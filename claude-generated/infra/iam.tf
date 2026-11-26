# The server's IAM role. The Lore container picks up these permissions
# automatically through the instance metadata service, so no AWS keys are
# stored on the server.

resource "aws_iam_role" "server" {
  name_prefix = "${var.name}-server-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_instance_profile" "server" {
  name_prefix = "${var.name}-server-"
  role        = aws_iam_role.server.name
}

# Emergency access: AWS Systems Manager Session Manager (a shell in the AWS
# console) in case Tailscale ever breaks. Opens no ports.
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.server.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Same S3 and DynamoDB actions Epic's example grants its Lore primary node.
resource "aws_iam_role_policy" "lore_storage" {
  name_prefix = "lore-storage-"
  role        = aws_iam_role.server.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "FragmentsBucket"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:DeleteObjectVersion",
          "s3:ListBucket",
          "s3:ListBucketVersions",
        ]
        Resource = [
          aws_s3_bucket.fragments.arn,
          "${aws_s3_bucket.fragments.arn}/*",
        ]
      },
      {
        Sid    = "LoreTables"
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:DeleteItem",
          "dynamodb:Query",
          "dynamodb:BatchGetItem",
          "dynamodb:DescribeTable",
          "dynamodb:TransactWriteItems",
        ]
        Resource = [
          aws_dynamodb_table.fragments.arn,
          aws_dynamodb_table.fragment_state.arn,
          aws_dynamodb_table.mutable.arn,
          aws_dynamodb_table.locks.arn,
          "${aws_dynamodb_table.locks.arn}/index/*",
        ]
      },
      {
        Sid    = "ServerParameters"
        Effect = "Allow"
        Action = ["ssm:GetParameter"]
        Resource = [
          aws_ssm_parameter.tailscale_auth_key.arn,
          aws_ssm_parameter.lore_image.arn,
        ]
      },
    ]
  })
}

# The Tailscale auth key, read once by the server at first boot.
# Encrypted with the AWS-managed SSM key. It is still recorded in Terraform
# state, which is why the state bucket is private and encrypted.
resource "aws_ssm_parameter" "tailscale_auth_key" {
  name  = "/${var.name}/tailscale-auth-key"
  type  = "SecureString"
  value = var.tailscale_auth_key
}

# Which Lore image the server runs. Read every time the Lore service starts,
# so upgrading is: change lore_version, `terraform apply`, then
# `sudo systemctl restart lore` on the server.
resource "aws_ssm_parameter" "lore_image" {
  name  = "/${var.name}/lore-image"
  type  = "String"
  value = local.lore_image
}
