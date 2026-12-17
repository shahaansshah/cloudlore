#!/bin/bash
set -euo pipefail

# --- NVMe setup ---
# Runs on every boot, before Docker: a stop/start returns a blank instance
# store, while a reboot keeps the filesystem and its cache.
cat > /usr/local/sbin/edge-cache-mount.sh <<'MOUNTSCRIPT'
#!/bin/bash
set -euo pipefail
DEV=$(lsblk -dpno NAME,MODEL | awk '/Instance Storage/ && !found {print $1; found=1}')
[[ -n "$DEV" ]] || exit 0
mountpoint -q /srv/urc && exit 0
blkid "$DEV" >/dev/null || mkfs.xfs "$DEV"
mkdir -p /srv/urc
mount "$DEV" /srv/urc
chown 65534:65534 /srv/urc
MOUNTSCRIPT
chmod 755 /usr/local/sbin/edge-cache-mount.sh

cat > /etc/systemd/system/edge-cache.service <<'UNIT'
[Unit]
Description=Format (if blank) and mount the edge pod cache disk
Before=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/edge-cache-mount.sh

[Install]
RequiredBy=docker.service
UNIT
systemctl daemon-reload
systemctl enable --now edge-cache.service

# --- Docker + ECR login (retry — NAT gateway may not be ready on first boot) ---
dnf clean all
dnf install -y docker
systemctl enable --now docker
ECR_OK=0
for i in $(seq 1 12); do
  aws ecr get-login-password --region ${ecr_region} | docker login --username AWS --password-stdin ${ecr_registry} && { ECR_OK=1; break; }
  echo "ECR login attempt $i failed, retrying in 10s..."
  sleep 10
done
[[ $ECR_OK -eq 1 ]] || { echo "FATAL: ECR login failed after 12 attempts"; exit 1; }

# --- Write tier CA cert ---
mkdir -p /opt/edge/certs
cat > /opt/edge/certs/write-tier-ca.pem <<'CACERT'
${ca_cert_pem}
CACERT

# --- Self-signed cert with IP SAN (CA:FALSE) ---
# Placeholder so the container can start; renew-cert.sh (run by SSM) replaces it.
INSTANCE_IP=$(TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60") && \
  curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/local-ipv4)
[[ -n "$INSTANCE_IP" ]] || { echo "FATAL: Could not retrieve instance IP from IMDS"; exit 1; }

openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
  -keyout /opt/edge/certs/server.key -out /opt/edge/certs/server.crt \
  -days 365 -nodes -subj "/CN=edge-pod" \
  -addext "subjectAltName=IP:$INSTANCE_IP" \
  -addext "basicConstraints=critical,CA:FALSE"

cat /opt/edge/certs/server.crt > /opt/edge/certs/fullchain.crt

# --- Combined CA bundle ---
cat /etc/pki/tls/certs/ca-bundle.crt /opt/edge/certs/write-tier-ca.pem > /opt/edge/certs/combined-ca.pem

# --- Run edge pod ---
docker run -d --name edge-pod \
  --restart unless-stopped \
  --network host \
  -v /srv/urc:/srv/urc \
  -v /opt/edge/certs:/certs:ro \
  -e LORE_ENV=docker \
  -e SSL_CERT_FILE=/certs/combined-ca.pem \
  -e LORE__SERVER__HTTP__PRESIGNED_URL_HMAC_KEY=${hmac_key} \
  -e LORE__SERVER__QUIC__CERTIFICATE__CERT_FILE=/certs/fullchain.crt \
  -e LORE__SERVER__QUIC__CERTIFICATE__PKEY_FILE=/certs/server.key \
  -e LORE__SERVER__GRPC__CERTIFICATE__CERT_FILE=/certs/fullchain.crt \
  -e LORE__SERVER__GRPC__CERTIFICATE__PKEY_FILE=/certs/server.key \
  -e LORE__SERVER__GRPC__VERIFY_CLIENT_CERTS=false \
  -e LORE__IMMUTABLE_STORE__MODE=composite \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__MODE=local \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__LOCAL__PATH=/srv/urc \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__LOCAL__MAX_SIZE=800000000000 \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__LOCAL__LOCAL__FLUSH_DELAY_SECONDS=10 \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__DURABLE__MODE=replicated \
  -e "LORE__IMMUTABLE_STORE__COMPOSITE__DURABLE__REPLICATED__REMOTE_URL=lore://${write_tier_dns}:41340" \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__DURABLE__REPLICATED__REGENERATE_RETRY__INITIAL_BACKOFF_MS=100 \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__DURABLE__REPLICATED__REGENERATE_RETRY__MAX_BACKOFF_MS=1000 \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__DURABLE__REPLICATED__REGENERATE_RETRY__MAX_ATTEMPTS=10 \
  -e LORE__IMMUTABLE_STORE__COMPOSITE__DURABLE__REPLICATED__PERIODIC_CLIENT_REFRESH_SECS=180 \
  -e LORE__MUTABLE_STORE__MODE=remote \
  -e "LORE__MUTABLE_STORE__REMOTE__REMOTE_URL=lores://${write_tier_dns}:41337" \
  -e LORE__LOCK_STORE__MODE=local \
  ${container_image}

# --- Tailscale setup ---
%{ if tailscale_auth_key != "" ~}
curl -fsSL https://tailscale.com/install.sh | sh
echo 'net.ipv4.ip_forward = 1' | tee -a /etc/sysctl.d/99-tailscale.conf
echo 'net.ipv6.conf.all.forwarding = 1' | tee -a /etc/sysctl.d/99-tailscale.conf
sysctl -p /etc/sysctl.d/99-tailscale.conf
tailscale up --auth-key='${tailscale_auth_key}' --hostname='${tailscale_hostname}'
tailscale set --advertise-routes="$INSTANCE_IP/32"
%{ endif ~}
