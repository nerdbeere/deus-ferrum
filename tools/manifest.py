"""Puts the version into the names of the archives, and writes latest.json, which installed
games and the internet server read to find updates.

python3 tools/manifest.py <version> <folder with the archives> <address of the downloads>
"""

import hashlib
import json
import sys
from pathlib import Path

version, folder, address = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
files = {}
NAMES = {
    "macos": "macos.zip",
    "windows": "windows.zip",
    "server-x86_64": "server-x86_64",
    "server-aarch64": "server-aarch64",
}
for platform, name in NAMES.items():
    archive = folder / f"deus-ferrum-{name}"
    if archive.exists():
        named = folder / f"deus-ferrum-{version}-{name}"
        archive.rename(named)
        archive = named
        files[platform] = {
            "url": f"{address}/{archive.name}",
            "size": archive.stat().st_size,
            "sha256": hashlib.sha256(archive.read_bytes()).hexdigest(),
        }
(folder / "latest.json").write_text(json.dumps({"version": version, "files": files}, indent=2))
