"""Puts the website together: python3 tools/website.py <output folder> [--published]

Takes `site/`, adds fonts and logos from `brand/`, films and pictures from `build/media`,
the published part of the changelog, and the pages of all commanders and units. Their numbers
come from the game in this folder; with `--published`, those of the current version stay as
they are on the website.

Every language gets the same pages, English at the top and the others in a folder. What is
between {{ and }} in `site/*.html` is translated with `site/<language>.po`, like the texts
of `pages.py` and `texts.json`. A missing translation stops this.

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
import po
from pages import SITE, Pages, address, folder
from po import ROOT

MEDIA = ROOT / "build/media"
out = Path(sys.argv[1])
version = subprocess.check_output([sys.executable, str(ROOT / "tools/version.py")]).decode().strip()
data = catalog.load(version, "--published" in sys.argv)
if not (MEDIA / "films.json").exists():
    sys.exit("There are no films yet: run tools/media.py first.")

if out.exists():
    shutil.rmtree(str(out))
shutil.copytree(str(ROOT / "site"), str(out), ignore=shutil.ignore_patterns("*.html", "texts.json", "*.po", ".gdignore"))
shutil.copytree(str(MEDIA), str(out / "media"))
shutil.copytree(str(ROOT / "brand/crests"), str(out / "images/crests"))
shutil.copytree(str(ROOT / "brand/fonts"), str(out / "fonts"))
for name in ["wordmark.svg", "emblem.svg", "icon.svg", "wordmark.webp", "wordmark_embers.webp"]:
    shutil.copy(str(ROOT / "brand" / name), str(out / "images"))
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


def changelog(language):
    name = "CHANGELOG.md" if language == "en" else f"CHANGELOG.{language}.md"
    versions = []
    for part in re.split(r"^## ", (ROOT / name).read_text(encoding="utf-8"), flags=re.M)[1:]:
        title, _, text = part.partition("\n")
        if title.strip() != "Next":
            is_open = "" if versions else " open"
            versions.append(f"<details{is_open}><summary>{inline(title)}</summary>\n{render(text)}\n</details>")
    return "\n".join(versions)


def changed(name):
    """Browsers keep these files; a new address makes them load a changed one. Empty if
    there is no such file."""
    file = out / name
    return f"{name}?{hashlib.sha256(file.read_bytes()).hexdigest()[:8]}" if file.exists() else ""


def written(pages, name, section="", scripts=()):
    """A page from `site/`. Its first lines are its title and its description."""
    text = re.sub(r"\{\{(.+?)\}\}", lambda match: pages.t(match[1]), (ROOT / "site" / name).read_text(encoding="utf-8"))
    title, description, text = re.fullmatch(r"<!-- title: ([^\n]+) -->\n<!-- description: ([^\n]+) -->\n(.+)", text, flags=re.S).groups()
    parts = {
        "changelog": lambda: changelog(pages.language),
        "commanders": pages.commander_stage,
        "commander count": lambda: str(len(pages.commanders)),
        "saints": pages.saint_rows,
        "units": pages.unit_strip,
    }

    def part(match):
        # <!-- loop battle images/battle.webp What it shows -->
        if match[1].startswith("loop "):
            _, film, still, *words = match[1].split(" ", 3)
            return pages.loop(film, pages.up(""), still, *words)
        return parts[match[1]]()

    text = re.sub(r"<!-- (.+?) -->", part, text)
    # The files that all languages share.
    text = re.sub(r'(src|href|poster)="(?=(images|media)/)', rf'\1="{pages.up("")}', text)
    return pages.page(title, description, "" if name == "index.html" else name, text, section, scripts)


(out / "data").mkdir()
(out / "data/catalog.json").write_text(json.dumps(data, indent=1, ensure_ascii=False), encoding="utf-8")
places, problems = [], []
for language in po.LANGUAGES:
    own = {} if language == "en" else {english: texts[0] for english, texts in po.read(ROOT / f"site/{language}.po").items()}
    texts = po.Texts(language, {**own, **data["translations"].get(language, {})})
    pages = Pages(data, changed, texts)
    made = {
        "index.html": written(pages, "index.html", scripts=["downloads.js"]),
        "lore.html": written(pages, "lore.html", "lore"),
        "technology.html": written(pages, "technology.html", "technology", ["swarm.js"]),
        "effects.html": written(pages, "effects.html", "units"),
        "privacy.html": written(pages, "privacy.html"),
        "units.html": pages.units_page(),
    }
    made.update((address(unit), pages.commander_page(unit) if unit["is_commander"] else pages.unit_page(unit)) for unit in pages.units)
    for path, text in made.items():
        file = out / folder(language) / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")
        places.append(folder(language) + ("" if path == "index.html" else path))
    problems += [f"site/{language}.po: missing: {text!r}" for text in texts.missing]
    # Numbers that are already published may have names that the game does not use any more.
    if "--published" not in sys.argv:
        problems += [f"site/{language}.po: belongs to no text any more: {text!r}" for text in own if text not in texts.used]
if problems:
    sys.exit("\n".join(problems))
(out / "sitemap.txt").write_text("".join(f"{SITE}{place}\n" for place in places))
