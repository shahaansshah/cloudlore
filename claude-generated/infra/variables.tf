variable "region" {
  description = "AWS region for everything. Pick one close to you and your collaborators."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for AWS resource names."
  type        = string
  default     = "cloudlore"
}

variable "lore_version" {
  description = "Lore server release to run, from ghcr.io/epicgames/lore/loreserver. Pin a version; read the release notes before changing it."
  type        = string
  default     = "0.13.0"
}

variable "instance_type" {
  description = "EC2 instance type. Must be x86_64 (the published image is linux/amd64). t3.small = 2 GB RAM; use t3.medium if Lore runs out of memory."
  type        = string
  default     = "t3.small"
}

variable "root_volume_gb" {
  description = "Server disk size: OS, Docker, the Lore image and a local cache of recently used file chunks."
  type        = number
  default     = 20
}

variable "cache_max_bytes" {
  description = "Upper limit for Lore's local chunk cache on the server disk. S3 stays the real copy; the cache only speeds up reads."
  type        = number
  default     = 8000000000 # 8 GB
}

variable "tailscale_auth_key" {
  description = "Tailscale auth key for the server (admin console > Settings > Keys). Use a one-off, pre-approved key with the tag tag:lore-server. Set it in terraform.tfvars or the TF_VAR_tailscale_auth_key environment variable, never in git."
  type        = string
  sensitive   = true
}

variable "tailscale_hostname" {
  description = "The server's name on your tailnet. Clients connect to <hostname>.<your-tailnet>.ts.net."
  type        = string
  default     = "lore-server"
}

variable "allow_tailscale_direct_udp" {
  description = "Open UDP 41641 so Tailscale can connect peers to the server directly instead of through slower relays. WireGuard only answers devices with valid keys."
  type        = bool
  default     = true
}

variable "budget_email" {
  description = "Email for AWS budget alerts. Leave null to skip creating the budget."
  type        = string
  default     = null
}

variable "budget_monthly_usd" {
  description = "Monthly budget that triggers alert emails at 80% and 100% (actual) and 100% (forecast)."
  type        = number
  default     = 30
}
