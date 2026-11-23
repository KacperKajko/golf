#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "$(uname -m)" != "x86_64" ]]; then
  echo "This installer currently supports x86_64 Ubuntu only." >&2
  exit 1
fi

read -r -p "GitHub repository URL (for example https://github.com/owner/repo): " REPOSITORY_URL
read -r -s -p "Short-lived runner registration token: " RUNNER_TOKEN
printf '\n'

if [[ ! "$REPOSITORY_URL" =~ ^https://github\.com/[^/]+/[^/]+/?$ ]]; then
  echo "Enter the repository URL in the form https://github.com/owner/repo." >&2
  exit 1
fi

RUNNER_VERSION="$(curl --fail --silent --show-error https://api.github.com/repos/actions/runner/releases/latest | jq -r '.tag_name | ltrimstr("v")')"
ASSET_NAME="actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz"
RELEASE_JSON="$(curl --fail --silent --show-error https://api.github.com/repos/actions/runner/releases/latest)"
ASSET_URL="$(jq -r --arg name "$ASSET_NAME" '.assets[] | select(.name == $name) | .browser_download_url' <<<"$RELEASE_JSON")"
ASSET_DIGEST="$(jq -r --arg name "$ASSET_NAME" '.assets[] | select(.name == $name) | .digest' <<<"$RELEASE_JSON")"

if [[ -z "$ASSET_URL" || "$ASSET_DIGEST" == "null" || "$ASSET_DIGEST" != sha256:* ]]; then
  echo "Could not find the runner release asset and its SHA-256 digest." >&2
  exit 1
fi

RUNNER_DIR=/opt/actions-runner
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"; unset RUNNER_TOKEN' EXIT

sudo install -d -o actions -g actions -m 0755 "$RUNNER_DIR"
curl --fail --location --silent --show-error "$ASSET_URL" -o "$TEMP_DIR/$ASSET_NAME"
printf '%s  %s\n' "${ASSET_DIGEST#sha256:}" "$TEMP_DIR/$ASSET_NAME" | sha256sum --check
sudo -u actions tar -xzf "$TEMP_DIR/$ASSET_NAME" -C "$RUNNER_DIR"
sudo "$RUNNER_DIR/bin/installdependencies.sh"
sudo -u actions "$RUNNER_DIR/config.sh" \
  --url "$REPOSITORY_URL" \
  --token "$RUNNER_TOKEN" \
  --name "$(hostname)" \
  --labels prod \
  --unattended \
  --replace
unset RUNNER_TOKEN
sudo "$RUNNER_DIR/svc.sh" install actions
sudo "$RUNNER_DIR/svc.sh" start
sudo "$RUNNER_DIR/svc.sh" status
