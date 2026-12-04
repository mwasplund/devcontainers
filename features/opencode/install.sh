#!/bin/sh
set -eu

# The framework uppercases the option id, so `version` arrives as VERSION.
OPENCODE_VERSION="${VERSION:-latest}"

apt-get update -qq
apt-get install -y -qq --no-install-recommends curl ca-certificates
rm -rf /var/lib/apt/lists/*

curl -fsSL https://opencode.ai/v2/install -o /tmp/opencode-install.sh

# The installer is a bash script; running it under `sh` (dash) breaks on
# `[[ ]]` syntax. It also honors a VERSION env var, so null it out when
# "latest" is requested to avoid it resolving a "vlatest" release.
if [ "${OPENCODE_VERSION}" = "latest" ]; then
  VERSION= bash /tmp/opencode-install.sh --no-modify-path
else
  bash /tmp/opencode-install.sh --version "${OPENCODE_VERSION}" --no-modify-path
fi
rm -f /tmp/opencode-install.sh

install -m 0755 /root/.opencode/bin/opencode /usr/local/bin/opencode

# The feature installs a seed script that the container entrypoint runs at
# start. It replays a host-extracted credential dump into the container's own
# OpenCode database, so an ephemeral container starts authenticated without
# ever sharing a live database file with the host.
FEATURE_DIR="$(dirname "$0")"
install -D -m 0755 "${FEATURE_DIR}/seed-auth" /usr/local/bin/opencode-seed-auth
