# Default Example

Write tier + 2 edge pods with Cloud Map service discovery. No auth.

## What it creates

- Write tier: ECS on c8gd.large with S3+DynamoDB storage, Cloud Map registration
- Edge pod 1: EC2 with NVMe cache in AZ-a
- Edge pod 2: EC2 with NVMe cache in AZ-b
- Cloud Map private DNS for edge pod → write tier discovery

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars
# Edit with your container image and CIDR

terraform init
terraform apply
```

## Repository

If `repository_name` is set in `terraform.tfvars`, a one-shot `create-repository` container in the write tier task creates that repository when the task starts. Existing repositories are left untouched, and changing the name does not delete the old one. `terraform apply` does not wait for it: check the `create-repository` stream in the `/ecs/lore-dev-loreserver` log group.

## Connect

```bash
lore clone lores://<edge_1_ip>:41337/my-repo
```

## Tear down

```bash
terraform destroy
# Takes ~12 minutes (capacity provider reconciliation)
```
