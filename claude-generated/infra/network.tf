# Uses the account's default VPC: a public subnet with internet access and no
# NAT gateway charges. The firewall below keeps Lore itself unreachable from
# the internet. It's only reachable over Tailscale.

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

resource "aws_security_group" "server" {
  name_prefix = "${var.name}-server-"
  description = "Lore server: no public Lore/SSH ports; access is through Tailscale"
  vpc_id      = data.aws_vpc.default.id

  lifecycle {
    create_before_destroy = true
  }
}

# Outbound: Tailscale, S3, DynamoDB, package updates, the image download.
resource "aws_vpc_security_group_egress_rule" "all_ipv4" {
  security_group_id = aws_security_group.server.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "all_ipv6" {
  security_group_id = aws_security_group.server.id
  ip_protocol       = "-1"
  cidr_ipv6         = "::/0"
}

# Optional: Tailscale's WireGuard port, so peers can connect directly rather
# than through Tailscale's relay servers (much faster for large files).
resource "aws_vpc_security_group_ingress_rule" "tailscale_wireguard" {
  count             = var.allow_tailscale_direct_udp ? 1 : 0
  security_group_id = aws_security_group.server.id
  description       = "Tailscale direct connections (WireGuard)"
  ip_protocol       = "udp"
  from_port         = 41641
  to_port           = 41641
  cidr_ipv4         = "0.0.0.0/0"
}
