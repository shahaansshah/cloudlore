#!/bin/bash
# Removes the Lore certificate authority from the current macOS user.
# If double-clicking is blocked, run it in Terminal:
#   bash uninstall-lore-certificate.command
set -euo pipefail

name="Lore Internal CA"
keychain="$HOME/Library/Keychains/login.keychain-db"
removed=0

# Each redeployment has its own CA with this name, so remove every match.
while security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; do
  hash=$(security find-certificate -c "$name" -Z "$keychain" | awk '/^SHA-1 hash:/ {print $3}')
  if ! security delete-certificate -t -Z "$hash" "$keychain"; then
    echo "Certificate was NOT removed."
    exit 1
  fi
  removed=$((removed + 1))
done

echo "Removed $removed certificate(s). Restart Lore Desktop."
