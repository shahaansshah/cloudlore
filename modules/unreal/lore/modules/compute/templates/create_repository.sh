#!/bin/bash
# Creates the Lore repository on the loreserver running in the same ECS task.
# Runs on every task start, so an existing repository is left untouched.
#
# Inputs (environment): REPOSITORY_NAME, LORE_CLI_VERSION, LORE_CLI_SHA256,
# LORE_CLI_TARGET, and /certs/ca.crt from the init-certs container.
set -euo pipefail

url="lores://localhost:41337/$REPOSITORY_NAME"
archive="lore-v$LORE_CLI_VERSION-$LORE_CLI_TARGET.tar.gz"
work=$(mktemp -d)
cd "$work"
export HOME="$work"

curl -fsSL --retry 5 --retry-all-errors -o "$archive" \
  "https://github.com/EpicGames/lore/releases/download/v$LORE_CLI_VERSION/$archive"
echo "$LORE_CLI_SHA256  $archive" | sha256sum -c -
tar -xzf "$archive" ./lore

# Trust the write tier CA. Set per command so curl keeps the system trust store.
lore() { SSL_CERT_FILE=/certs/ca.crt timeout 60 "$work/lore" --non-interactive "$@"; }

for attempt in $(seq 1 60); do
  if lore repository info "$url" >/dev/null 2>&1; then
    echo "Repository '$REPOSITORY_NAME' exists."
    exit 0
  fi

  # create also makes a working tree in the current directory, so use a new one.
  mkdir "tree-$attempt"
  if (cd "tree-$attempt" && lore repository create "$url" --identity terraform); then
    echo "Repository '$REPOSITORY_NAME' created."
    exit 0
  fi

  echo "Attempt $attempt failed (server may still be starting), retrying in 5s..."
  sleep 5
done

echo "FATAL: could not create repository '$REPOSITORY_NAME'"
exit 1
