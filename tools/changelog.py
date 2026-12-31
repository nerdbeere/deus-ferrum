"""Reads and prepares CHANGELOG.md, and prepares its German twin CHANGELOG.de.md.

python3 tools/changelog.py notes 0.2.0     the text for a release
python3 tools/changelog.py release 0.3.0   turns "Next" into this version, dated today
python3 tools/changelog.py check           fails if there is nothing under "Next"
"""

import datetime
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MONTHS = {
    "CHANGELOG.md": "January February March April May June July August September October November December",
    "CHANGELOG.de.md": "Januar Februar März April Mai Juni Juli August September Oktober November Dezember",
}
text = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")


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
    for name, months in MONTHS.items():
        file = ROOT / name
        day = f"{today.day}{'.' if '.de' in name else ''} {months.split()[today.month - 1]} {today.year}"
        news = file.read_text(encoding="utf-8").replace("## Next\n", f"## Next\n\n## {sys.argv[2]} ({day})\n", 1)
        file.write_text(news, encoding="utf-8")
