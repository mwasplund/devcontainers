# OpenCode devcontainer feature

Installs the OpenCode V2 CLI. Credential seeding is optional: if you only want the CLI, add the feature without configuring a host export or mount. Startup skips the import when no seed is present or the installed CLI does not support standalone auth import.

## Opt in to credential seeding

Copy `features/opencode/extract-auth.sh` from this repository into the consuming project's `.devcontainer/opencode-extract-auth.sh`. Feature packages are installed inside the container, so their scripts are not available on the host before container creation. Dev Container features cannot define a host-side `initializeCommand`.

In a trusted dev container, add the host export command and a read-only mount to the project's `.devcontainer/devcontainer.json` (alongside its OpenCode feature reference):

```json
{
  "initializeCommand": [
    "sh",
    "${localWorkspaceFolder}/.devcontainer/opencode-extract-auth.sh",
    "${localWorkspaceFolder}/.devcontainer/opencode-auth/seed.json"
  ],
  "mounts": [
    "source=${localWorkspaceFolder}/.devcontainer/opencode-auth,target=/usr/local/share/opencode-auth,type=bind,readonly"
  ]
}
```

Set up the ignore rules before creating the seed: ignore `.devcontainer/opencode-auth/` in the consuming project's `.gitignore` and exclude `opencode-auth/` from `.devcontainer/.dockerignore` when the build context is `.devcontainer` (or `.devcontainer/opencode-auth/` from the workspace-root `.dockerignore` when building from the workspace root). The seed contains secrets and must not be sent in the image build context. The host command creates the directory before Docker mounts it. Keep other files out of this directory.

The host script calls `opencode auth export --standalone`, writes to a private mode-`0600` temporary file, and atomically publishes the completed JSON seed. It looks for `opencode` on `PATH` and under `~/.opencode/bin` for GUI applications that do not inherit shell startup settings. Export errors stop container initialization without overwriting an existing seed; a successful export of `[]` means there are no saved accounts. Mounting the *directory* (rather than the file) ensures container restarts see new snapshots after atomic replacement.

The feature runs `opencode-seed-auth` as the container's remote user at startup. It imports the seed with `opencode auth import --standalone`, reloads the shared OpenCode server so an open TUI sees the available models, and leaves the host seed in place. If the container user's UID differs from the host's, it uses passwordless `sudo -n` to copy the seed to a temporary mode-`0600` file, then imports **as the remote user**. The container therefore needs passwordless sudo when the mounted seed is not readable directly; alternatively, configure the remote user's UID to match the host's. Import errors fail the hook instead of silently logging out; a reload error warns but does not undo a successful import. Each container has its own credential database and refreshes OAuth tokens independently; importing an existing credential ID is a no-op.

### Upgrading from feature 0.3

Change the host script's output path from `.devcontainer/opencode-auth-seed.json` to `.devcontainer/opencode-auth/seed.json`, and configure the directory mount and ignore rules as above. Copy the current `extract-auth.sh` into the project. Older file-mounted configurations cannot see atomically replaced seeds on an already-running container. Rebuild the container to apply the new mount; the old seed file can then be removed securely from the host.

## Host prerequisite

The host must have saved credentials that OpenCode V2 reads. Check with `opencode auth list`; an export returns `[]` if there are no saved accounts. Environment-only credentials are not exported. V2 migrates supported legacy `auth.json` credentials when its database is initialized; if the account is still missing from `auth list`, reconnect on the host with `/connect` or `opencode auth login` before starting the container.

## Test the scripts

The scripts report errors without printing the seed or raw CLI diagnostics. On failure, inspect the Dev Container initialize and post-start logs, or run `opencode-seed-auth` in the container. Do not share seed files or unredacted CLI logs.

With OpenCode V2 installed on the host, extract credentials into a private location:

```sh
sh features/opencode/extract-auth.sh /tmp/opencode/auth/seed.json
```

Seed a disposable OpenCode data directory and inspect its integrations:

```sh
XDG_DATA_HOME=/tmp/opencode/test-data XDG_CONFIG_HOME=/tmp/opencode/test-config \
  OPENCODE_AUTH_SEED_FILE=/tmp/opencode/auth/seed.json \
  sh features/opencode/seed-auth
XDG_DATA_HOME=/tmp/opencode/test-data XDG_CONFIG_HOME=/tmp/opencode/test-config \
  opencode auth list --standalone
```
