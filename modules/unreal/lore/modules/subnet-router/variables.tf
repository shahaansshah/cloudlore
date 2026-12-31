variable "vpc_id" {
  description = "VPC whose CIDR the router advertises to the tailnet"
  type        = string
  nullable    = false
}

variable "subnet_id" {
  description = "Public subnet for the router, so Tailscale clients can connect to it directly rather than through a relay"
  type        = string
  nullable    = false
}

variable "server_security_group_id" {
  description = "Security group ID of the write tier (the router is granted ingress on 41337)"
  type        = string
  nullable    = false
}

variable "tailscale_auth_key" {
  description = "Tailscale auth key used to join the router to the tailnet"
  type        = string
  nullable    = false
  sensitive   = true

  validation {
    condition     = var.tailscale_auth_key != ""
    error_message = "A Tailscale auth key is required: without it the router forwards nothing."
  }
}

variable "instance_type" {
  description = "ARM64 (Graviton) instance type. All client traffic passes through this instance."
  type        = string
  default     = "t4g.nano"
  nullable    = false
}

variable "name_prefix" {
  description = "Name prefix for all resources created by this module"
  type        = string
  default     = "lore"
  nullable    = false
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default     = {}
  nullable    = false
}
