"""Prints the version of the game, or sets it: python3 tools/version.py [0.2.0]"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLACES = {
    ROOT / "project.godot": r'(?m)^(config/version=")([^"]+)(")',
    ROOT / "rust/Cargo.toml": r'(\[workspace\.package\]\nversion = ")([^"]+)(")',
}

versions = set()
for path, pattern in PLACES.items():
    text = path.read_text()
    match = re.search(pattern, text) or sys.exit(f"No version in {path}")
    versions.add(match[2])
    if len(sys.argv) > 1:
        path.write_text(re.sub(pattern, rf"\g<1>{sys.argv[1]}\g<3>", text))
if len(sys.argv) == 1:
    if len(versions) != 1:
        sys.exit(f"The versions differ: {versions}")
    print(versions.pop())
