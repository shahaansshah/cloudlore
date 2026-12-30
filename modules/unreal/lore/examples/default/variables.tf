variable "container_image" {
  description = "Loreserver container image URI (e.g., 123456789012.dkr.ecr.us-west-2.amazonaws.com/loreserver:arm64)"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}\\.dkr\\.ecr\\.", var.container_image))
    error_message = "Must be an ECR image URI. Format: <account_id>.dkr.ecr.<region>.amazonaws.com/<repo>:<tag>"
  }
}

variable "repository_name" {
  description = "Lore repository to create on the write tier; null skips creation"
  type        = string
  default     = null
}

variable "allowed_ingress_cidrs" {
  description = "CIDR blocks allowed to reach the Lore write tier"
  type        = list(string)
}

variable "tailscale_auth_key" {
  description = "Tailscale auth key for the subnet router"
  type        = string
  sensitive   = true
}