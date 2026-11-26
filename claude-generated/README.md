# cloudlore

A small, always-on [Lore](https://epicgames.github.io/lore/) version control server on AWS for a personal 3D animation project, shared privately over [Tailscale](https://tailscale.com/).

```
You + collaborators (LoreGUI / lore CLI + Tailscale app)
        │  private, encrypted Tailscale network
        ▼
EC2 t3.small, Ubuntu 24.04 ── Docker: ghcr.io/epicgames/lore/loreserver:0.13.0
        │  IAM role (no stored AWS keys)
        ├──► S3 bucket         file content
        └──► DynamoDB tables   chunk index, branch pointers, file locks
```

- **No public ports for Lore or SSH.** Only devices on your tailnet can reach the server; Tailscale is the access control (Lore's own login is off).
- **Trusted TLS certificate** from `tailscale cert` (Let's Encrypt), renewed automatically.
- **Durable data** lives in S3 and DynamoDB, with S3 versioning and DynamoDB point-in-time recovery. The server itself is disposable.
- **Everything is Terraform**, with state stored in a private S3 bucket.

Approximate cost: **about $21/month** (EC2 about $15, public IPv4 address about $3.60, 20 GB disk about $1.60, S3/DynamoDB about $1 at under 10 GB), plus data transfer out of AWS (about $0.09/GB beyond the free 100 GB/month).

## Layout

| Path | What |
|---|---|
| `bootstrap/` | One-time: creates the S3 bucket for Terraform state |
| `infra/` | The Lore server: S3, DynamoDB, IAM, firewall, EC2, startup script, budget alert |
| `infra/user_data.sh.tftpl` | First-boot script: installs Docker and Tailscale, gets the certificate, runs Lore as a systemd service |
| `tailscale/policy.hujson` | Tailscale access rules to paste into the admin console |
| `local/compose.yaml` | Run the same Lore image on your PC with local storage, for testing |

## Setup

### 0. Tools and accounts

Installed on this PC: Git, Docker Desktop, Tailscale, Terraform, AWS CLI, `lore`.

- **AWS account:** turn on MFA for the root user, then create an everyday admin login, preferably with IAM Identity Center.
- **Tailscale account:** the free Personal plan.

### 1. Try Lore locally (optional, free)

```bash
docker compose -f local/compose.yaml up -d
curl -i http://127.0.0.1:41339/health_check
lore repository create lore://127.0.0.1:41337/test
lore clone lore://127.0.0.1:41337/test test
docker compose -f local/compose.yaml down
```

Inside the cloned folder, add files, then run:

```bash
lore stage --scan .
lore commit "message"
lore push
```

Plain `lore stage .` only stages files Lore already knows are changed (`lore dirty`). Files you add or edit in Blender or Explorer need `--scan`.

Tested on 2026-11-14 with the 0.13.0 server image and the 0.12.0 CLI: create, commit and push, then a fresh clone produced byte-identical files.

### 2. Prepare Tailscale

In the [admin console](https://login.tailscale.com/admin):

1. **DNS page:** make sure **MagicDNS** is on, and turn on **HTTPS Certificates**. The server's certificate depends on this.
2. **Access controls:** merge in `tailscale/policy.hujson`, putting your collaborators' Tailscale login emails in `group:lore-users`. This also defines `tag:lore-server`, which the auth key below needs.
3. **Settings > Keys > Generate auth key:** set Reusable to off, Pre-approved to on (if shown), and Tags to `tag:lore-server`. Copy the key; you'll need it in step 5.

### 3. Sign in to AWS from this PC

```bash
aws configure sso
```

Or use `aws configure` with an access key for your admin user. Then check it works:

```bash
aws sts get-caller-identity
```

### 4. Create the Terraform state bucket (once)

```bash
cd bootstrap
terraform init
terraform apply
```

Copy `infra/backend.hcl.example` to `infra/backend.hcl` and put in the `state_bucket` value it prints.

### 5. Create the server

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars   # paste the Tailscale auth key; optionally budget_email
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

The first boot takes 2–5 minutes. The server then appears in Tailscale as `lore-server`.

### 6. Check it

```bash
tailscale ssh ubuntu@lore-server
sudo cat /var/log/cloudlore-setup.log
sudo journalctl -u lore -f
```

From your PC:

```bash
curl -i http://lore-server:41339/health_check
lore repository create lores://lore-server.<your-tailnet>.ts.net:41337/my-project
lore clone lores://lore-server.<your-tailnet>.ts.net:41337/my-project my-project
```

Use the full `.ts.net` name: it's what the certificate is issued for. If the client rejects `lores://`, try `lore://`.

### 7. Add collaborators

Either:
- invite them to your tailnet (Admin console > Users > Invite) and add their email to `group:lore-users`, or
- share just the server with them (Machines > `lore-server` > Share).

They install Tailscale and LoreGUI, sign in, and connect to the URL above. To remove someone, remove them in Tailscale.

## Operations

| Task | How |
|---|---|
| Lore logs | `tailscale ssh ubuntu@lore-server`, then `sudo journalctl -u lore -f` |
| Restart Lore | `sudo systemctl restart lore` |
| Upgrade Lore | Read the [release notes](https://github.com/EpicGames/lore/releases), set `lore_version` in `terraform.tfvars`, run `terraform apply`, then `sudo systemctl restart lore` on the server |
| Save money when idle | Stop the instance in the EC2 console (the disk and IPv4 address are still billed) |
| Emergency shell if Tailscale breaks | EC2 console > instance > Connect > Session Manager |
| Certificate renewal | Automatic: a weekly timer, which restarts Lore only when the certificate changed |
| OS security updates | Automatic: Ubuntu's unattended-upgrades |

### Replacing the server

The server holds no project data (only a cache), so replacing it is safe:

1. Remove the old `lore-server` machine in the Tailscale admin console.
2. Put a **new** one-off auth key in `terraform.tfvars`.
3. Run:

```bash
terraform apply -replace=aws_instance.server
```

### Teardown

The S3 bucket and DynamoDB tables are protected (`prevent_destroy` and deletion protection), so `terraform destroy` stops before touching your project data. Remove those protections deliberately only if you really mean to delete the project.

## Notes and limits

- **Lore is pre-1.0.** Expect breaking changes between versions. Keep the version pinned and read release notes before upgrading.
- **Permissions are all-or-nothing:** anyone who can reach the server can read and write. Per-user permissions need Lore's JWT authentication. Epic's repository has OIDC examples in `contrib/oidc/` (Dex, Authentik).
- **Where the setup comes from:** the DynamoDB key schemas and Lore storage settings come from Epic's own example, [`contrib/aws`](https://github.com/EpicGames/lore/tree/v0.13.0/contrib/aws) (v0.13.0). Re-check them when upgrading Lore.
- **Tailscale's auth key** is kept in SSM Parameter Store (encrypted) and in Terraform state, which is why the state bucket is private and encrypted. It's one-off, so it's useless once the server has joined.
