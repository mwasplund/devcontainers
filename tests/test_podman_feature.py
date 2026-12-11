"""Feature contract and installer gates with fake commands; no tool installs."""

import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

FEATURE = Path(__file__).resolve().parents[1] / "features/podman-in-podman"


class PodmanFeatureTests(unittest.TestCase):
    def test_native_metadata_and_upgrade_version(self):
        feature = json.loads((FEATURE / "devcontainer-feature.json").read_text())
        self.assertEqual(feature["version"], "0.2.0")
        self.assertEqual(feature["securityOpt"], ["seccomp=unconfined", "unmask=/proc/*"])
        self.assertEqual(feature["mounts"], [
            {"source": "podman-in-podman-storage-${devcontainerId}", "target": "/home/vscode/.local/share/containers", "type": "volume"},
            {"source": "/dev/net/tun", "target": "/dev/net/tun", "type": "bind"},
        ])
        for key in ("privileged", "entrypoint", "capAdd", "containerEnv", "postStartCommand", "postCreateCommand"):
            self.assertNotIn(key, feature)

    def test_reference_cli_fixture_uses_a_child_feature_path(self):
        root = FEATURE.parents[1]
        config = json.loads((root / "test/podman-in-podman/.devcontainer/devcontainer.json").read_text())
        self.assertEqual(config["features"], {"./features/podman-in-podman": {}})
        workflow = (root / ".github/workflows/test-podman-feature-pr.yml").read_text()
        staging = 'cp -a features/podman-in-podman/. "$fixture/.devcontainer/features/podman-in-podman/"'
        self.assertLess(workflow.index(staging), workflow.index("devcontainer build"))
        self.assertIn(".devcontainer/features/", (root / "test/podman-in-podman/.gitignore").read_text().splitlines())
        self.assertNotIn("workspaceMount", config)
        self.assertNotIn("devcontainer up", workflow)
        self.assertNotIn("devcontainer exec", workflow)
        self.assertNotIn("docker run", workflow)
        self.assertNotIn("docker volume", workflow)

    def run_installer(self, directory, *, release="26.04", version="5.7.0", user="vscode", uid="0"):
        root = Path(directory)
        commands = root / "bin"
        commands.mkdir(exist_ok=True)
        log = root / "commands.log"
        log.write_text("")
        os_release = root / "os-release"
        os_release.write_text("ID=ubuntu\nVERSION_ID=" + release + "\n")
        # Replace only the image OS lookup in the copied fixture; production has
        # no test flags and every image-build command below is a recording stub.
        installer = (FEATURE / "install.sh").read_text()
        self.assertEqual(installer.count(". /etc/os-release"), 1)
        fixture = root / "install.sh"
        fixture.write_text(installer.replace(". /etc/os-release", '. "' + str(os_release) + '"'))
        stub = commands / "stub"
        stub.write_text('''#!/bin/sh
name=${0##*/}
printf '%s %s\n' "$name" "$*" >> "$COMMAND_LOG"
case "$name" in
  id) if [ "$1" = -u ]; then printf '%s\n' "$TEST_UID"; else printf 'vscode\n'; fi ;;
  getent) printf 'vscode:x:1000:1000::/home/vscode:/bin/bash\n' ;;
  podman) printf 'podman version %s\n' "$TEST_VERSION" ;;
  dpkg) exec /usr/bin/dpkg "$@" ;;
esac
''')
        stub.chmod(0o755)
        for name in ("id", "getent", "podman", "apt-get", "chmod", "setcap", "install", "rm", "dpkg"):
            path = commands / name
            if not path.exists():
                path.symlink_to(stub)
        env = os.environ | {"PATH": str(commands) + ":" + os.environ["PATH"], "COMMAND_LOG": str(log), "TEST_VERSION": version, "TEST_UID": uid, "_REMOTE_USER": user}
        result = subprocess.run(["sh", str(fixture)], env=env, capture_output=True, text=True)
        return result, log.read_text()

    def test_install_preserves_native_profile(self):
        with tempfile.TemporaryDirectory() as directory:
            result, log = self.run_installer(directory)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("apt-get install -y podman podman-compose uidmap slirp4netns libcap2-bin", log)
        self.assertIn("chmod u-s /usr/bin/newuidmap /usr/bin/newgidmap", log)
        self.assertIn("setcap cap_setuid=ep /usr/bin/newuidmap", log)
        self.assertIn("setcap cap_setgid=ep /usr/bin/newgidmap", log)
        self.assertIn("/home/vscode/.local/share/containers", log)
        self.assertNotIn("system migrate", log)
        self.assertNotIn("system reset", log)

    def test_rejects_wrong_platform_user_and_non_root_before_install(self):
        for kwargs in ({"release": "24.04"}, {"user": "root"}, {"uid": "1000"}):
            with self.subTest(kwargs=kwargs), tempfile.TemporaryDirectory() as directory:
                result, log = self.run_installer(directory, **kwargs)
            self.assertNotEqual(result.returncode, 0)
            self.assertNotIn("apt-get", log)

    def test_rejects_missing_or_old_package_before_helper_setup(self):
        for version in ("4.9.3", "5.6.9", "5.7.0-rc1", "unknown", ""):
            with self.subTest(version=version), tempfile.TemporaryDirectory() as directory:
                result, log = self.run_installer(directory, version=version)
            self.assertNotEqual(result.returncode, 0)
            self.assertNotIn("setcap", log)
            self.assertNotIn("install -d", log)


if __name__ == "__main__":
    unittest.main()
