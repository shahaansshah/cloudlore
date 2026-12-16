# =============================================================================
# Required
# =============================================================================

variable "vpc_id" {
  description = "VPC ID where the edge pod will be deployed"
  type        = string
  nullable    = false
}

variable "subnet_id" {
  description = "Subnet ID for the edge pod instance"
  type        = string
  nullable    = false
}

variable "server_security_group_id" {
  description = "Security group ID of the write tier (edge pod is granted ingress)"
  type        = string
  nullable    = false
}

variable "container_image" {
  description = "Docker image URI for the Lore server (must match instance architecture)"
  type        = string
  nullable    = false
}

variable "write_tier_dns" {
  description = "DNS name of the write tier (Cloud Map). Used for both gRPC branch resolution (:41337) and QUIC replication (:41340)."
  type        = string
  nullable    = false
}

variable "ca_certificate_pem" {
  description = "PEM-encoded CA certificate of the write tier (for TLS verification)"
  type        = string
  nullable    = false
  sensitive   = true
}

# =============================================================================
# Optional
# =============================================================================

variable "instance_type" {
  description = "EC2 instance type. c8gd.large x 16 for full bandwidth (32 vCPU exempts internet egress cap)."
  type        = string
  default     = "c8gd.large"
  nullable    = false
}

variable "name_prefix" {
  description = "Name prefix for all resources created by this module"
  type        = string
  default     = "edge"
  nullable    = false
}

variable "hmac_key" {
  description = "64-char hex HMAC key for presigned URLs. Generated if null."
  type        = string
  default     = null
  sensitive   = true
}

variable "allowed_ingress_cidrs" {
  description = "CIDRs allowed to reach the edge pod (QUIC:41337, gRPC:41337, HTTP:41339)"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "tailscale_auth_key" {
  description = "Tailscale auth key; empty skips Tailscale"
  type        = string
  default     = ""
  sensitive   = true
}

variable "tailscale_hostname" {
  description = "Tailscale device name, the first label of the pod's ts.net address. Null = name_prefix."
  type        = string
  default     = null
}

variable "cert_renew_schedule" {
  description = "SSM schedule for the certificate check. Give each pod its own time so restarts don't overlap."
  type        = string
  default     = "cron(0 8 * * ? *)"
  nullable    = false
}
