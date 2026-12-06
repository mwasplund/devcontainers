# OpenCode devcontainer feature

Installs the OpenCode V2 CLI. Credential seeding is optional and uses only the `OPENCODE_AUTH_SEED_JSON` environment variable.

To enable seeding, configure MILS to supply the raw JSON exported by `opencode auth export --standalone` as `OPENCODE_AUTH_SEED_JSON` in the container before its startup hooks run. Exporting and managing the secret are outside the feature; no host script, seed file, or mount is required.

The startup hook does nothing if the variable is unset or empty. Otherwise, it runs as the container's remote user and streams the JSON into `opencode auth import --standalone`. It warns and skips if the installed CLI does not support standalone import. Import errors fail the hook without printing credentials or raw CLI diagnostics. After a successful import, the hook asks the shared OpenCode server to reload; a reload failure only warns.

The feature leaves the environment variable in place for the lifetime of the container. Only inject it into trusted containers, and do not commit the secret value to project configuration. OpenCode stores imported credentials in the remote user's own database.
