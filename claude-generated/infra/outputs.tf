output "instance_id" {
  description = "EC2 instance ID (for the AWS console, or Session Manager emergency access)."
  value       = aws_instance.server.id
}

output "lore_image" {
  description = "Lore server image the server runs."
  value       = local.lore_image
}

output "fragments_bucket" {
  description = "S3 bucket holding your project's file content."
  value       = aws_s3_bucket.fragments.id
}

output "dynamodb_tables" {
  description = "DynamoDB tables used by Lore."
  value = {
    fragments      = aws_dynamodb_table.fragments.name
    fragment_state = aws_dynamodb_table.fragment_state.name
    mutable        = aws_dynamodb_table.mutable.name
    locks          = aws_dynamodb_table.locks.name
  }
}

output "next_steps" {
  description = "How to reach the server once it has booted (2-5 minutes)."
  value       = <<-EOT
    1. Find the server in the Tailscale admin console as "${var.tailscale_hostname}".
       Its full name is ${var.tailscale_hostname}.<your-tailnet>.ts.net
    2. Shell:   tailscale ssh ubuntu@${var.tailscale_hostname}
       Setup log: sudo cat /var/log/cloudlore-setup.log
       Lore log:  sudo journalctl -u lore -f
    3. Health:  curl http://${var.tailscale_hostname}:41339/health_check
    4. Create a repo: lore repository create lores://${var.tailscale_hostname}.<your-tailnet>.ts.net:41337/<repo>
  EOT
}
