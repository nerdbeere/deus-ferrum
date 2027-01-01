"""Shows how well the game runs for players who share it:
python3 tools/performance.py ubuntu@203.0.113.7 [days]

Instead of a server, it can also be a folder with the files. Without a number of days, it
takes all that the server still has. docs/server.md tells what the columns mean.
"""

import json
import subprocess
import sys
from datetime import datetime, timedelta
from pathlib import Path
from statistics import median

FOLDER = "/var/lib/deus-ferrum"
NAME = "[0-9]" * 4 + "-[0-9][0-9]-[0-9][0-9].jsonl"
# A group with fewer matches says little.
FEW = 5


def read(source, since):
    """The lines of all files from this day on. The name of a file is its day."""
    if Path(source).is_dir():
        files = sorted(path for path in Path(source).glob(NAME) if path.stem >= since)
        return [line for path in files for line in path.read_text(encoding="utf-8").splitlines()]
    command = f"""sudo sh -c 'cd {FOLDER} && for file in {NAME}; do
        if [ -f "$file" ] && [ "$(echo "$file" | tr -d -c 0-9)" -ge {since.replace("-", "")} ]; then cat "$file"; fi
    done'"""
    answer = subprocess.run(["ssh", source, command], stdout=subprocess.PIPE)
    if answer.returncode:
        sys.exit(f"Cannot read {FOLDER} on {source}. Run tools/deploy_server.sh once if it does not exist.")
    return answer.stdout.decode("utf-8").splitlines()


def middle(matches, value):
    values = [value(match) for match in matches]
    values = [number for number in values if number is not None]
    return median(values) if values else None


def rate(matches, name, unit):
    """How often per minute, over all matches together."""
    minutes = sum(match[unit] or 0 for match in matches) / (60 if unit == "seconds" else 1)
    return sum(match[name] for match in matches) / minutes if minutes else None


def per_second(match):
    return 1000 / match["frame_usual"] if match["frame_usual"] else None


COLUMNS = [
    ("matches", "{}", len),
    ("FPS", "{:.0f}", lambda matches: middle(matches, per_second)),
    ("slow ms", "{:.0f}", lambda matches: middle(matches, lambda m: m["frame_slow"])),
    ("hitches/min", "{:.1f}", lambda matches: rate(matches, "hitches", "seconds")),
    ("ping ms", "{:.0f}", lambda matches: middle(matches, lambda m: m["ping_usual"])),
    ("stalls/min", "{:.1f}", lambda matches: rate(matches, "stalls", "minutes")),
    ("server ms", "{:.1f}", lambda matches: middle(matches, lambda m: m["server_usual"])),
    ("worst ms", "{:.0f}", lambda matches: max(m["server_worst"] or 0 for m in matches)),
]


def table(title, matches, key):
    groups = {}
    for match in matches:
        groups.setdefault(key(match), []).append(match)
    width = max(len(title), *map(len, groups)) + 2
    print("\n" + title.ljust(width) + "".join(name.rjust(len(name) + 2) for name, _, _ in COLUMNS))
    for name, group in sorted(groups.items(), key=lambda pair: -len(pair[1])):
        cells = []
        for column, form, value in COLUMNS:
            number = value(group)
            cells.append(("-" if number is None else form.format(number)).rjust(len(column) + 2))
        print(name.ljust(width) + "".join(cells) + ("  few" if len(group) < FEW else ""))


def main():
    if len(sys.argv) not in (2, 3) or len(sys.argv) == 3 and not sys.argv[2].isdigit():
        sys.exit(__doc__)
    since = "0000-00-00"
    if len(sys.argv) == 3:
        since = (datetime.utcnow() - timedelta(days=int(sys.argv[2]) - 1)).strftime("%Y-%m-%d")
    matches = [json.loads(line) for line in read(sys.argv[1], since)]
    if not matches:
        sys.exit("Nobody has shared anything in this time.")
    shadows = ["off", "simple", "fine"]
    table("All", matches, lambda m: "")
    table("Version", matches, lambda m: m["version"])
    table("Map", matches, lambda m: f"{m['map']}, {m['players']} players")
    table("Graphics card", matches, lambda m: m["graphics"] or "unknown")
    table("System", matches, lambda m: m["system"].split(" ")[0] or "unknown")
    table("Picture", matches, lambda m: f"{m['height']} lines, {(m['render_scale'] or 0):.0%}, shadows {shadows[min(m['shadows'], 2)]}")
    table("Frame limit", matches, lambda m: "VSync" if m["has_vsync"] else str(m["frame_limit"] or "none"))


main()
