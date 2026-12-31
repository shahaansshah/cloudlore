output "instance_id" {
  description = "Router instance ID (for SSM Session Manager)"
  value       = aws_instance.router.id
}

output "private_ip" {
  description = "Router private IP, which appears in its default Tailscale machine name"
  value       = aws_instance.router.private_ip
}
