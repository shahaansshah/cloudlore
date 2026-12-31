# Tailscale subnet router: gives tailnet members a route into the VPC.

data "aws_vpc" "this" {
  id = var.vpc_id
}

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# =============================================================================
# Security Group
# =============================================================================

resource "aws_security_group" "router" {
  name_prefix = "${var.name_prefix}-router-"
  description = "Tailscale subnet router"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-router" })

  lifecycle {
    create_before_destroy = true
  }
}

# The only inbound port: WireGuard, for direct (non-relayed) connections.
resource "aws_vpc_security_group_ingress_rule" "tailscale" {
  #checkov:skip=CKV_AWS_24: UDP 41641 only; Tailscale peers can be anywhere and are authenticated by WireGuard
  security_group_id = aws_security_group.router.id
  description       = "Tailscale direct connections"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 41641
  to_port           = 41641
  ip_protocol       = "udp"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.router.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "write_tier_from_router" {
  for_each = toset(["tcp", "udp"])

  security_group_id            = var.server_security_group_id
  description                  = "Subnet router ${each.value}"
  referenced_security_group_id = aws_security_group.router.id
  from_port                    = 41337
  to_port                      = 41337
  ip_protocol                  = each.value
}

# =============================================================================
# IAM Role + Instance Profile (SSM Session Manager)
# =============================================================================

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "router" {
  name_prefix        = "${var.name_prefix}-router-"
  assume_role_policy = data.aws_iam_policy_document.assume.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.router.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "router" {
  name_prefix = "${var.name_prefix}-router-"
  role        = aws_iam_role.router.name
  tags        = var.tags
}

# =============================================================================
# EC2 Instance
# =============================================================================

resource "aws_instance" "router" {
  #checkov:skip=CKV_AWS_88: A public IP is required for direct Tailscale connections
  #checkov:skip=CKV_AWS_126: Detailed monitoring not needed for a packet forwarder
  #checkov:skip=CKV_AWS_135: EBS optimization is built in on t4g
  ami                         = data.aws_ssm_parameter.al2023_ami.value
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.router.name
  vpc_security_group_ids      = [aws_security_group.router.id]

  # Strip CRLF in case the template was checked out on Windows.
  user_data_base64 = base64encode(replace(templatefile("${path.module}/userdata.sh.tpl", {
    vpc_cidr           = data.aws_vpc.this.cidr_block
    tailscale_auth_key = var.tailscale_auth_key
  }), "\r\n", "\n"))

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required" # IMDSv2 only
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  tags = merge(var.tags, { Name = "${var.name_prefix}-subnet-router" })

  # Replacing the router drops everyone's access until its new route is
  # approved, so a new AMI or boot script edit must not do that on its own.
  # Force a rebuild with `terraform apply -replace=...`. Changing
  # instance_type resizes in place (stop, modify, start).
  lifecycle {
    ignore_changes = [ami, user_data_base64, associate_public_ip_address]
  }
}
