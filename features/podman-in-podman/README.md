# Podman-in-Podman Feature

This Feature installs Podman 5.7+, podman-compose and rootless prerequisites using Ubuntu 26.04's signed distribution packages and verifies the installed engine version. It supports the `vscode` user with home `/home/vscode`. Podman selects its own storage driver, runtime, networking and cgroup settings. There is no custom engine configuration, Python runtime helper, storage bootstrap, API supervisor, readiness loop, privileged flag or host engine socket. This is the current supported distribution release, not a promise to install every newer upstream Podman release immediately.

Feature 0.2.0 requires an Ubuntu 26.04 base. Consumers upgrading from 0.1.0 must change their base image and OCI digest pin together. Keep the existing storage volume name and user mappings, stop and join users of the old engine, and take application-level backups of valuable data before recreating the development environment. The installer never resets, deletes, migrates or changes ownership of an existing engine graph. Retain older digest pins for Ubuntu 24.04 consumers until they deliberately upgrade.

At image-build time, the Feature replaces the mapping helpers' setuid-root bits with `cap_setuid=ep` for `newuidmap` and `cap_setgid=ep` for `newgidmap`. This preserves the caller's effective UID so the helpers can manage its child user namespace without requiring outer `CAP_SYS_ADMIN`.

## Outer-container access and risks

Nested container execution, including image-build `RUN` steps, is the purpose of this Feature; installing a CLI that can only run `podman info` is not sufficient. The Feature declares the following outer-container settings in `devcontainer-feature.json` so a consuming project does not have to guess them:

| Feature setting | Why it is needed | Security and portability cost |
| --- | --- | --- |
| `securityOpt: seccomp=unconfined` | With the tested rootless host's default seccomp profile, the inner `crun` fails at `sethostname`. Declaring this independently avoids relying on another Feature to disable seccomp. | Removes the outer container's syscall filter for all its processes. This is a substantial reduction in isolation, not a way to grant root or host capabilities; a different outer profile might not need it. |
| `securityOpt: unmask=/proc/*` | The outer engine otherwise makes `/proc/sys` read-only and masks other `/proc` children. The inner runtime needs writable namespaced sysctls and an unmodified proc tree to mount proc for its own containers. Neither `unmask=/proc/sys` nor literal `unmask=/proc` worked in the tested setup. | Exposes all normally masked/read-only `/proc` child paths to outer-container processes, not just network sysctls. Namespace and kernel permissions still apply, but the wider visibility and potential writes are an explicit trust-boundary change. This is not `unmask=ALL`, which would also affect paths outside `/proc`. |
| Bind mount `/dev/net/tun` | Rootless network setup needs the host TUN device; without it `slirp4netns` cannot start. The Feature spec has no `devices` property, so it declares a device-file bind rather than a project-specific `--device` flag. | Makes the host TUN device accessible inside the Dev Container, subject to the outer engine's device policy. Hosts without this device, or runtimes that deny opening a bind-mounted device, cannot use this profile; do not broaden device access or use privileged mode as a fallback. |

These settings were verified with the reference Dev Container CLI on a rootless Podman 4.9 host using isolated Ubuntu 24.04 and Dev Containers base images. They are not a guarantee on every host/runtime; evaluate their security implications before enabling this Feature. The image-build helper file capabilities are limited to UID/GID mapping, but they also expand what the `vscode` user can do within the host-allocated subordinate ID ranges. Keep those ranges representable and the helper binaries root-owned, and do not use a host engine socket or add `SYS_ADMIN` to bypass a failed qualification.

## Native storage

A single named volume, `podman-in-podman-storage-${devcontainerId}`, is mounted at the user's normal `/home/vscode/.local/share/containers` directory. The image prepares that directory for `vscode`; the outer engine initializes and mounts the volume. Podman manages all images, containers, volumes and cache inside it. The stable Dev Container ID permits reuse on rebuild; a different ID selects a different volume. Volume permissions and actual nested operation still require qualification on the selected outer engine.

The Feature does not relocate, copy, chown or delete an existing engine graph. Other engines' volumes and stores remain untouched. Back up/export valuable application data before changing engines or storage locations; restoring it is an explicit operator action, not an implicit conversion or reset.

## Optional API service

The Podman CLI and podman-compose do not require a daemon. Podman discovers and initializes its own runtime directory; the Feature does not override `XDG_RUNTIME_DIR` or add lifecycle hooks. If an application needs Podman's API, start the native service with its default socket in a separate terminal:

```sh
podman system service --time=0
```

Podman reports errors directly, Ctrl-C stops the service, and there is no hidden background manager or PID bookkeeping. The Feature does not start it automatically or configure any application's API client. Endpoint selection, networking overrides and test-library settings belong to the consuming project's configuration. Ordinary Podman CLI commands continue to use the local engine by default.

## Verification

`python3 -m unittest discover -s tests -p 'test_*.py'` checks the platform/version gates, namespace-helper setup, build-fixture staging and preservation of native storage/security metadata using fake image-build commands. It installs nothing and is not rootless qualification. The Podman Feature PR workflow builds the local Feature with a reference Dev Container CLI and verifies installation/version admission inside the image; it does not create a Dev Container, run nested containers or publish an archive. Docker can build this image but cannot run its Podman-specific `unmask=/proc/*` profile. Live rootless networking, native API environment updates and retained-storage reopen remain unverified for 0.2.0 and require explicit qualification on a compatible Podman host before production enablement. Build-only CI success is not a passing or skipped runtime test.

## Compatibility and host requirements

Reference the published Feature as `"ghcr.io/mwasplund/devcontainers/podman-in-podman:0": {}` in `devcontainer.json`, or use a local path if testing before publication. The chosen Dev Container implementation must support Feature volumes and the `${devcontainerId}` substitution. Rebuild the development container to apply the Feature; do not execute the installer inside an existing container to retrofit it.

Nested rootless Podman still needs usable user namespaces, newuidmap/newgidmap, representable subordinate UID/GID ranges and appropriate kernel/mount/network/cgroup support. Merely installing packages or adding a cache volume does not provide missing outer capabilities. An outer no-new-privileges policy can prevent mapping helpers from working. The Feature deliberately relaxes only the documented outer seccomp and `/proc` protections, does not change subordinate IDs, and never falls back to rootful/privileged execution. Inspect native Podman failures rather than hiding them behind further custom configuration; real container and any required API-client tests are still necessary.
