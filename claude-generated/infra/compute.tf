# The Lore server: one small Ubuntu EC2 instance. At first boot, its startup
# script (user_data.sh.tftpl) installs Docker and Tailscale, joins your tailnet,
# gets a trusted TLS certificate from Tailscale, and starts Lore under systemd.

# Canonical's current Ubuntu 24.04 LTS image for x86_64.
data "aws_ssm_parameter" "ubuntu_ami" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

locals {
  lore_image = "ghcr.io/epicgames/lore/loreserver:${var.lore_version}"

  # Lore server settings, passed to the container as environment variables.
  # Same storage layout as Epic's primary node (contrib/aws/compute.tf): a local
  # cache on disk in front of S3 + DynamoDB.
  lore_env = {
    LORE_ENV         = "docker"
    LORE_CONFIG_PATH = "/etc/lore/config"
    AWS_REGION       = var.region

    # Default warns below 10 GiB free, which a 20 GB disk always is.
    LORE__SERVER__LOCAL_STORE_MONITOR__LOW_SPACE_THRESHOLD_BYTES = "2147483648" # 2 GiB

    LORE__SERVER__QUIC__CERTIFICATE__CERT_FILE = "/certs/server.crt"
    LORE__SERVER__QUIC__CERTIFICATE__PKEY_FILE = "/certs/server.key"
    LORE__SERVER__GRPC__CERTIFICATE__CERT_FILE = "/certs/server.crt"
    LORE__SERVER__GRPC__CERTIFICATE__PKEY_FILE = "/certs/server.key"

    LORE__IMMUTABLE_STORE__MODE                                         = "composite"
    LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__MODE                       = "local"
    LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__LOCAL__PATH                = "/srv/cache"
    LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__LOCAL__MAX_SIZE            = tostring(var.cache_max_bytes)
    LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__LOCAL__FLUSH_DELAY_SECONDS = "10"
    LORE__IMMUTABLE_STORE__COMPOSITE__DURABLE__MODE                     = "aws"
    LORE__MUTABLE_STORE__MODE                                           = "aws"
    LORE__LOCK_STORE__MODE                                              = "aws"

    LORE__PLUGINS__AWS__IMMUTABLE_STORE__S3_BUCKET                     = aws_s3_bucket.fragments.id
    LORE__PLUGINS__AWS__IMMUTABLE_STORE__DYNAMODB_FRAGMENTS_TABLE      = aws_dynamodb_table.fragments.name
    LORE__PLUGINS__AWS__IMMUTABLE_STORE__DYNAMODB_FRAGMENT_STATE_TABLE = aws_dynamodb_table.fragment_state.name
    LORE__PLUGINS__AWS__MUTABLE_STORE__DYNAMODB_TABLE                  = aws_dynamodb_table.mutable.name
    LORE__PLUGINS__AWS__LOCK_STORE__DYNAMODB_TABLE                     = aws_dynamodb_table.locks.name
  }
}

resource "aws_instance" "server" {
  ami                    = data.aws_ssm_parameter.ubuntu_ami.value
  instance_type          = var.instance_type
  subnet_id              = sort(data.aws_subnets.default.ids)[0]
  vpc_security_group_ids = [aws_security_group.server.id]
  iam_instance_profile   = aws_iam_instance_profile.server.name

  # Needed for outbound internet without a NAT gateway (~$3.60/month).
  associate_public_ip_address = true

  # IMDSv2 only. Hop limit 2 lets the Lore *container* reach the metadata
  # service to pick up the IAM role's credentials.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_gb
    encrypted   = true
  }

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    region             = var.region
    ts_key_param       = aws_ssm_parameter.tailscale_auth_key.name
    image_param        = aws_ssm_parameter.lore_image.name
    tailscale_hostname = var.tailscale_hostname
    lore_env           = join("\n", [for k in sort(keys(local.lore_env)) : "${k}=${local.lore_env[k]}"])
  })

  # The startup script only runs on first boot. Don't rebuild the server just
  # because the script or the latest Ubuntu image changed; replace it
  # deliberately instead (see README: "Replacing the server").
  user_data_replace_on_change = false

  lifecycle {
    ignore_changes = [ami, user_data]
  }

  tags = {
    Name = "${var.name}-lore-server"
  }
}
