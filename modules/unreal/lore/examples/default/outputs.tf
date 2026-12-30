output "write_tier_dns" {
  value = module.lore.write_tier_discovery_dns
}

output "router_instance_id" {
  value = module.router.instance_id
}

output "router_private_ip" {
  value = module.router.private_ip
}

output "ca_certificate_pem" {
  value     = module.lore.ca_certificate_pem
  sensitive = true
}
