# Claude Agent ACP Dev Container Feature

Installs the [`@agentclientprotocol/claude-agent-acp`](https://github.com/agentclientprotocol/claude-agent-acp) adapter to `/usr/local/bin/claude-agent-acp`. Cambium and other Agent Client Protocol (ACP) clients run this command to use Claude Code; the `claude` CLI alone does not speak ACP.

```json
{
  "features": {
    "ghcr.io/devcontainers/features/node:1": {
      "version": "26"
    },
    "ghcr.io/mwasplund/devcontainers/claude-agent-acp:0": {
      "version": "0.117.0"
    }
  }
}
```

The `version` option selects the adapter's npm release, not the Feature release. Omit it to install the latest release.

Node.js 22 or newer and npm must come from the base image or the Node Feature. The build fails if they are missing or too old.

The adapter brings its own Claude Code executable, so the Claude Code CLI Feature is optional. Add that Feature to use `claude` in a terminal.

## Authentication

The Feature does not mount, import or store credentials. Sign in inside the container, or supply `CLAUDE_CODE_OAUTH_TOKEN` in its environment. In Cambium, store the token as a project secret.
