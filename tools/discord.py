"""Posts a published version and its changelog to our Discord server.

python3 tools/changelog.py notes 0.2.0 > notes.md
DISCORD_WEBHOOK=https://discord.com/api/webhooks/... python3 tools/discord.py 0.2.0 notes.md
"""

import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

RELEASES = "https://github.com/nerdbeere/deus-ferrum/releases/tag/v"
EMBER = 0xFF6A1A
# Discord refuses a longer description.
LIMIT = 4096


def shorten(notes, link):
    """Keeps complete lines only, so that no entry stops in the middle."""
    if len(notes) <= LIMIT:
        return notes
    rest = f"\n\n[Read the full changelog]({link})"
    lines = notes[: LIMIT - len(rest) + 1].split("\n")[:-1]
    while lines and (not lines[-1].strip() or lines[-1].startswith("#")):
        lines.pop()
    return "\n".join(lines) + rest


def message(version, notes):
    link = RELEASES + version
    return {
        "embeds": [{"title": f"Deus Ferrum {version}", "url": link, "description": shorten(notes, link), "color": EMBER}],
        "allowed_mentions": {"parse": []},
    }


def post(webhook, content):
    # Discord blocks the default user agent of Python. With "wait", it reports if the message was saved.
    headers = {"Content-Type": "application/json", "User-Agent": "DeusFerrum (https://deusferrum.dev, 1.0)"}
    request = urllib.request.Request(webhook + "?wait=true", json.dumps(content).encode(), headers)
    try:
        urllib.request.urlopen(request, timeout=30).close()
    except urllib.error.HTTPError as error:
        sys.exit(f"Discord refused the message: {error.code} {error.read().decode(errors='replace')}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    webhook = os.environ.get("DISCORD_WEBHOOK", "").strip()
    if not webhook:
        sys.exit("DISCORD_WEBHOOK is empty. Add the address of the webhook to the secrets of the repository.")
    post(webhook, message(sys.argv[1], Path(sys.argv[2]).read_text(encoding="utf-8").strip()))
