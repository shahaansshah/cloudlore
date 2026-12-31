#!/bin/bash
set -euo pipefail

# --- Swap (a nano has 512 MB, too little for some package installs) ---
dd if=/dev/zero of=/swapfile bs=1M count=1024
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab

# --- IP forwarding ---
cat > /etc/sysctl.d/99-tailscale.conf <<'SYSCTL'
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
SYSCTL
sysctl -p /etc/sysctl.d/99-tailscale.conf

# --- Tailscale ---
curl -fsSL https://tailscale.com/install.sh | sh
tailscale up --auth-key='${tailscale_auth_key}'
tailscale set --advertise-routes='${vpc_cidr}'
