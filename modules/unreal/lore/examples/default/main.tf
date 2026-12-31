provider "aws" {
  region = "us-east-2"
}

# =============================================================================
# Write Tier
# =============================================================================

module "lore" {
  source = "../../"

  project_prefix        = "lore"
  environment           = "dev"
  container_image       = var.container_image
  allowed_ingress_cidrs = var.allowed_ingress_cidrs
  instance_type         = "c8gd.large"
  repository_name       = var.repository_name

  enable_deletion_protection = false
  enable_force_destroy       = true
  asg_desired_size           = 1
  auth_mode                  = "none"
}

# =============================================================================
# Tailscale Subnet Router
# =============================================================================

module "router" {
  source = "../../modules/subnet-router"

  vpc_id                   = module.lore.vpc_id
  subnet_id                = module.lore.public_subnet_ids[0]
  server_security_group_id = module.lore.server_security_group_id
  tailscale_auth_key       = var.tailscale_auth_key
  instance_type            = "t4g.nano" # t4g.small for more sustained bandwidth
  name_prefix              = "lore-dev"
}
