# Default Example

Write tier + a Tailscale subnet router. No auth.

## What it creates

- Write tier: ECS on c8gd.large with S3+DynamoDB storage, in a private subnet
- Subnet router: `t4g.nano` in a public subnet, forwarding tailnet traffic into the VPC
- Cloud Map private DNS for the write tier (`write-tier.lore-dev.internal`)

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars
# Edit with your container image, CIDR and Tailscale auth key

terraform init
terraform apply
```

## Tailscale setup

1. In the admin console, approve the router's `10.0.0.0/16` route (**Machines > the router > Edit route settings**). The router appears under its default OS name, built from `router_private_ip`.
2. Under **DNS**, add the nameserver `10.0.0.2`, restricted to `lore-dev.internal`.

Linux clients also need `sudo tailscale set --accept-routes`.

## Repository

If `repository_name` is set in `terraform.tfvars`, a one-shot `create-repository` container in the write tier task creates that repository when the task starts. Existing repositories are left untouched, and changing the name does not delete the old one. `terraform apply` does not wait for it: check the `create-repository` stream in the `/ecs/lore-dev-loreserver` log group.

## Connect

Windows users first run `install-lore-certificate.cmd`, which `terraform apply` generates in this folder.

```bash
lore clone lores://write-tier.lore-dev.internal:41337/my-repo
```

## Resizing the router

Change `instance_type` in `main.tf` and run `terraform apply`. The instance is stopped, resized and started, not replaced, so its Tailscale login and approved route are kept. Access is interrupted while it restarts.

## Tear down

```bash
terraform destroy
# Takes ~12 minutes (capacity provider reconciliation)
```

Then remove the router from the Tailscale admin console.
