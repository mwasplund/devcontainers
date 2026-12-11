#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "podman-in-podman: Feature installation must run as image-build root" >&2
    exit 1
fi

. /etc/os-release
if [ "$ID" != ubuntu ] || [ "$VERSION_ID" != 26.04 ]; then
    echo "podman-in-podman: this Feature requires an Ubuntu 26.04 base for distro-packaged Podman 5.7+" >&2
    exit 1
fi

if [ "${_REMOTE_USER:-vscode}" != vscode ] || [ "$(getent passwd vscode | cut -d: -f6)" != /home/vscode ]; then
    echo "podman-in-podman: this local Feature expects remoteUser vscode with home /home/vscode" >&2
    exit 1
fi

apt-get update
# Keep the distro's recommended engine/runtime/network dependencies rather than
# maintaining our own runtime, storage-driver or networking configuration.
DEBIAN_FRONTEND=noninteractive apt-get install -y \
    podman podman-compose uidmap slirp4netns libcap2-bin
apt-get clean
rm -rf /var/lib/apt/lists/*

podman_version=$(podman --version | awk '{print $3}')
if ! printf '%s\n' "$podman_version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || ! dpkg --compare-versions "$podman_version" ge 5.7.0; then
    echo "podman-in-podman: packages did not provide Podman 5.7+; rebuild with a supported Ubuntu 26.04 base" >&2
    exit 1
fi

# Replace setuid-root with mapping-only capabilities so the helpers retain the
# caller's UID and can manage its child namespace without outer CAP_SYS_ADMIN.
chmod u-s /usr/bin/newuidmap /usr/bin/newgidmap
setcap cap_setuid=ep /usr/bin/newuidmap
setcap cap_setgid=ep /usr/bin/newgidmap

install -d -m 0700 -o vscode -g "$(id -gn vscode)" \
    /home/vscode/.local /home/vscode/.local/share /home/vscode/.local/share/containers

# No privileged flag, host socket, subordinate-ID edits, runtime host command or
# image-build service startup. Podman owns container/cache management. The native
# volume is initialized from this image directory by the outer engine.
