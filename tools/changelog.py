"""Reads and prepares CHANGELOG.md.

python3 tools/changelog.py notes 0.2.0     the text for a release
python3 tools/changelog.py release 0.3.0   turns "Next" into this version, dated today
python3 tools/changelog.py check           fails if there is nothing under "Next"
"""

import datetime
import re
import sys
from pathlib import Path

FILE = Path(__file__).resolve().parent.parent / "CHANGELOG.md"
text = FILE.read_text()


def part(title):
    match = re.search(rf"^## {re.escape(title)}\b[^\n]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    return match[1].strip() if match else ""


task = sys.argv[1]
if task == "notes":
    notes = part(sys.argv[2]) or sys.exit(f"CHANGELOG.md says nothing about {sys.argv[2]}")
    print(notes)
    print(f"\nAll players of a LAN match need version {sys.argv[2]}. Older versions update themselves at the next start.")
elif task == "check":
    if not part("Next"):
        sys.exit('CHANGELOG.md has nothing under "Next". Write down what is new for players first.')
elif task == "release":
    today = datetime.date.today()
    title = f"## {sys.argv[2]} ({today.day} {today:%B %Y})"
    FILE.write_text(text.replace("## Next\n", f"## Next\n\n{title}\n", 1))
