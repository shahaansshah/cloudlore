# =============================================================================
# TLS — publicly trusted Tailscale certificate, issued and renewed through SSM
# =============================================================================
# Requires MagicDNS and HTTPS Certificates to be enabled for the tailnet.
# Changes to the script apply to running pods without replacing them.

resource "aws_ssm_association" "renew_cert" {
  count = nonsensitive(var.tailscale_auth_key != "") ? 1 : 0

  name                = "AWS-RunShellScript"
  association_name    = "${var.name_prefix}-renew-cert"
  schedule_expression = var.cert_renew_schedule
  compliance_severity = "HIGH"

  targets {
    key    = "InstanceIds"
    values = [aws_instance.edge.id]
  }

  parameters = {
    # Strip CRLF in case the file was checked out on Windows.
    commands = replace(file("${path.module}/renew-cert.sh"), "\r\n", "\n")
  }

  # The pod needs its SSM permissions before the first run.
  depends_on = [aws_iam_role_policy_attachment.ssm]
}
