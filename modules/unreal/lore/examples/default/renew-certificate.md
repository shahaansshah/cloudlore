# Renew the write tier certificate

The write tier's server certificate lasts **one year from the day it was created**.
The CA that signs it lasts 10 years. Renewing only the server certificate keeps the
same CA, so **collaborators and edge pods need no changes**.

Renew about a month before it expires. If it has already expired, the same steps
apply, but connections fail until you finish.

## 1. Check the expiry date (optional)

With Tailscale connected and the subnet route in place, run in Git Bash:

```bash
openssl s_client -connect write-tier.lore-dev.internal:41337 -alpn h2 </dev/null 2>/dev/null \
  | openssl x509 -noout -enddate
```

## 2. Replace the certificate

In PowerShell:

```powershell
aws login
cd C:\Users\shaha\Documents\cloudlore\modules\unreal\lore\examples\default
terraform apply -replace='module.lore.module.compute.tls_locally_signed_cert.server[0]'
```

Before approving, check the plan. It should replace the server certificate and its
secret version. It should **not** replace `tls_self_signed_cert.ca`.

## 3. Restart the write tier

The server reads certificates only at startup:

```powershell
aws ecs update-service --cluster lore-dev-cluster --service lore-dev-loreserver --force-new-deployment --region us-east-2
```

Expect a short interruption.

## 4. Verify

Wait a few minutes, repeat step 1, and check that the date has moved forward a year.
Then push or pull from Lore Desktop.

## When the CA expires (10 years)

Replace the CA too, then update the edge pods' copy of it and send every
collaborator a newly generated `install-lore-certificate.cmd`.
