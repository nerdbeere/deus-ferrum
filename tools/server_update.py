"""Keeps the internet server up to date. tools/deploy_server.sh installs it there, and a
timer runs it every minute.

It reads the same latest.json as installed games. A new version starts next to the running
one, takes over its port, and the old one ends after its last match.
"""

import hashlib
import json
import os
import platform
import re
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

REPOSITORY = "https://github.com/nerdbeere/deus-ferrum/releases/"
VERSIONS = Path("/usr/local/lib/deus-ferrum")
ADMIN = "http://localhost:47811"
# From before versions could take over from each other.
OLD_UNIT = Path("/etc/systemd/system/deus-ferrum.service")


def number(version):
    return tuple(int(part) for part in version.split("."))


def unit(version):
    return f"deus-ferrum@{version}.service"


def systemctl(*arguments):
    return subprocess.run(["systemctl", *arguments], capture_output=True, text=True)


def is_active(name):
    return systemctl("is-active", "--quiet", name).returncode == 0


def admin(path, method="GET"):
    request = urllib.request.Request(ADMIN + path, method=method, headers={"X-Deus-Ferrum": "update"})
    with urllib.request.urlopen(request, timeout=5) as answer:
        return answer.read()


def serving():
    """The version that lets new players in."""
    try:
        return json.loads(admin("/state"))["version"]
    except (OSError, ValueError, KeyError):
        return None


def installed():
    names = [path.name for path in VERSIONS.iterdir()]
    return sorted((name for name in names if re.fullmatch(r"\d+\.\d+\.\d+", name)), key=number)


def install(version, file):
    if not file["url"].startswith(REPOSITORY):
        sys.exit(f"Not from this repository: {file['url']}")
    with urllib.request.urlopen(file["url"], timeout=60) as answer:
        content = answer.read()
    if hashlib.sha256(content).hexdigest() != file["sha256"]:
        sys.exit(f"The download of {version} failed.")
    new = VERSIONS / "new"
    new.write_bytes(content)
    new.chmod(0o755)
    # All at once, so that there is never half a server.
    os.replace(new, VERSIONS / version)


def leave_old_unit():
    """Whether the server from before is gone. It cannot hand over, so wait until it is empty."""
    if not OLD_UNIT.exists():
        return True
    if is_active("deus-ferrum.service"):
        admin("/closing/on", "POST")
        rooms = json.loads(admin("/state"))["rooms"]
        if rooms:
            print(f"Waiting for the last matches of the old server: {len(rooms)}")
            return False
    systemctl("disable", "--now", "deus-ferrum.service")
    OLD_UNIT.unlink()
    systemctl("daemon-reload")
    return True


def main():
    with urllib.request.urlopen(REPOSITORY + "latest/download/latest.json", timeout=20) as answer:
        latest = json.load(answer)
    version = latest["version"]
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        sys.exit(f"Not a version: {version}")
    known = installed()
    # Never back to an older one.
    if known and number(version) < number(known[-1]):
        version = known[-1]
    if version not in known:
        file = latest["files"].get(f"server-{platform.machine()}")
        if not file:
            print(f"Version {version} has no server for this computer.")
            return
        install(version, file)
        print(f"Installed {version}")
    if not is_active(unit(version)):
        if not leave_old_unit():
            return
        systemctl("reset-failed", unit(version))
        systemctl("start", unit(version))
        for _ in range(50):
            if serving() == version:
                break
            time.sleep(0.2)
        else:
            # The one before still has the port, and the next run tries again.
            systemctl("stop", unit(version))
            (VERSIONS / version).unlink()
            sys.exit(f"Version {version} does not start: journalctl -u {unit(version)}")
        # Only the newest one starts with the computer.
        systemctl("enable", unit(version))
        print(f"Version {version} is serving")
    for old in installed():
        if old != version:
            systemctl("disable", unit(old))
            if not is_active(unit(old)):
                (VERSIONS / old).unlink()
                print(f"Removed {old}")


main()
