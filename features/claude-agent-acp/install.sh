#!/bin/sh
set -eu

# The framework uppercases the option id, so `version` arrives as VERSION.
ADAPTER_VERSION="${VERSION:-latest}"

if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
  echo "claude-agent-acp: Node.js and npm are required; add ghcr.io/devcontainers/features/node or use an image that includes them." >&2
  exit 1
fi

NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
if [ "${NODE_MAJOR}" -lt 22 ]; then
  echo "claude-agent-acp: Node.js 22 or newer is required, found $(node --version)." >&2
  exit 1
fi

# Install under /usr/local rather than npm's default prefix: with nvm that
# prefix belongs to one Node version, and the command would disappear from
# PATH when another version is selected.
npm install --global --prefix /usr/local --no-audit --no-fund \
  "@agentclientprotocol/claude-agent-acp@${ADAPTER_VERSION}"

test -x /usr/local/bin/claude-agent-acp
