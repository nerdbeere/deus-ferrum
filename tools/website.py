"""Puts the website together: python3 tools/website.py <output folder> [--published]

Takes `site/`, adds fonts and logos from `brand/`, films and pictures from `build/media`,
the published part of CHANGELOG.md, and the pages of all commanders and units. Their numbers
come from the game in this folder; with `--published`, those of the current version stay as
they are on the website.

To look at the result: python3 -m http.server --directory <output folder>
"""

import hashlib
import html
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

import catalog
from pages import Pages, address

ROOT = Path(__file__).resolve().parent.parent
MEDIA = ROOT / "build/media"
out = Path(sys.argv[1])
version = subprocess.check_output([sys.executable, str(ROOT / "tools/version.py")]).decode().strip()
data = catalog.load(version, "--published" in sys.argv)
if not (MEDIA / "films.json").exists():
    sys.exit("There are no films yet: run tools/media.py first.")

if out.exists():
    shutil.rmtree(str(out))
shutil.copytree(str(ROOT / "site"), str(out), ignore=shutil.ignore_patterns("texts.json", ".gdignore"))
shutil.copytree(str(MEDIA), str(out / "media"))
shutil.copytree(str(ROOT / "brand/crests"), str(out / "images/crests"))
shutil.copytree(str(ROOT / "brand/fonts"), str(out / "fonts"))
for name in ["wordmark", "emblem", "icon"]:
    shutil.copy(str(ROOT / f"brand/{name}.svg"), str(out / "images"))
# Otherwise GitHub would run it through Jekyll.
(out / ".nojekyll").touch()


def inline(text):
    text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", html.escape(text))
    return re.sub(r"\[(.+?)\]\((https://.+?)\)", r'<a href="\2">\1</a>', text)


def render(markdown):
    lines, in_list = [], False
    for line in markdown.strip().splitlines():
        is_item = line.startswith("- ")
        if is_item != in_list:
            lines.append("<ul>" if is_item else "</ul>")
            in_list = is_item
        if is_item:
            lines.append(f"<li>{inline(line[2:])}</li>")
        elif line.startswith("### "):
            lines.append(f"<h4>{inline(line[4:])}</h4>")
        elif line.strip():
            lines.append(f"<p>{inline(line)}</p>")
    return "\n".join(lines + (["</ul>"] if in_list else []))


parts = re.split(r"^## ", (ROOT / "CHANGELOG.md").read_text(), flags=re.M)[1:]
versions = []
for part in parts:
    title, _, text = part.partition("\n")
    if title.strip() != "Next":
        is_open = "" if versions else " open"
        versions.append(f"<details{is_open}><summary>{inline(title)}</summary>\n{render(text)}\n</details>")


def changed(name):
    """Browsers keep these files; a new address makes them load a changed one. Empty if
    there is no such file."""
    file = out / name
    return f"{name}?{hashlib.sha256(file.read_bytes()).hexdigest()[:8]}" if file.exists() else ""


pages = Pages(data, json.loads((MEDIA / "films.json").read_text()), changed)
(out / "data").mkdir()
(out / "data/catalog.json").write_text(json.dumps(data, indent=1, ensure_ascii=False))
(out / "commanders").mkdir()
places = ["", "units.html"]
for unit in pages.commanders:
    path = address(unit)
    places.append(path)
    (out / path).write_text(pages.commander_page(unit))
(out / "units.html").write_text(pages.units_page())
(out / "sitemap.txt").write_text("".join(f"https://deusferrum.dev/{place}\n" for place in places))

page = out / "index.html"
text = page.read_text()
parts = {
    "changelog": "\n".join(versions),
    "commanders": pages.commander_cards(),
    "commander count": str(len(pages.commanders)),
    "units": pages.unit_strip(),
}
for name, part in parts.items():
    text = text.replace(f"<!-- {name} -->", part)
for name in ["style.css", "downloads.js"]:
    text = text.replace(f'"{name}"', f'"{changed(name)}"')
page.write_text(text)
