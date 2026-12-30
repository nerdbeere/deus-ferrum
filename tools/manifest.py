"""Writes latest.json, which installed games read to find updates.

python3 tools/manifest.py <version> <folder with the archives> <address of the downloads>
"""

import hashlib
import json
import sys
from pathlib import Path

version, folder, address = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
files = {}
for platform in ["macos", "windows"]:
    archive = folder / f"deus-ferrum-{platform}.zip"
    if archive.exists():
        files[platform] = {
            "url": f"{address}/{archive.name}",
            "size": archive.stat().st_size,
            "sha256": hashlib.sha256(archive.read_bytes()).hexdigest(),
        }
(folder / "latest.json").write_text(json.dumps({"version": version, "files": files}, indent=2))
