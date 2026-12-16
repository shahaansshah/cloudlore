#!/bin/sh
# Gets or renews the pod's publicly trusted Tailscale (Let's Encrypt) certificate
# and restarts the edge pod container only when the certificate has changed.
# Run by the SSM association in cert.tf.
#
# Do not use double curly braces in this file: SSM treats them as parameters.
set -eu

CERT_DIR=/opt/edge/certs
LOADED="$CERT_DIR/.loaded.sha256"

running() {
  [ -n "$(docker ps -q -f 'name=^edge-pod$' -f status=running)" ]
}

fqdn() {
  tailscale status --json | python3 -c '
import json, sys
status = json.load(sys.stdin)
if status.get("BackendState") == "Running":
    print(status["Self"]["DNSName"].rstrip("."))
'
}

# On a new pod this can start before the boot script has finished.
NAME=""
for i in $(seq 1 60); do
  NAME=$(fqdn 2>/dev/null || true)
  if [ -n "$NAME" ] && running; then break; fi
  sleep 10
done
[ -n "$NAME" ] || { echo "FATAL: Tailscale is not connected"; exit 1; }
running || { echo "FATAL: edge-pod container is not running"; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
tailscale cert --cert-file "$TMP/fullchain.crt" --key-file "$TMP/server.key" "$NAME"

NEW=$(sha256sum "$TMP/fullchain.crt" | cut -d' ' -f1)
if [ -f "$LOADED" ] && [ "$(cat "$LOADED")" = "$NEW" ]; then
  echo "Certificate for $NAME is unchanged"
  exit 0
fi

# cp onto the existing files keeps their ownership and permissions.
cp "$TMP/fullchain.crt" "$CERT_DIR/fullchain.crt"
cp "$TMP/server.key" "$CERT_DIR/server.key"
docker restart edge-pod
sleep 15
running || { echo "FATAL: edge-pod did not stay up with the new certificate"; exit 1; }

# Recorded last, so a failed restart is retried on the next run.
echo "$NEW" > "$LOADED"
echo "Installed certificate for $NAME"
