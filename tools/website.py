"""Puts the website together: python3 tools/website.py <output folder> [--published]

Takes `site/`, adds fonts and logos from `brand/`, films and pictures from `build/media`,
the published part of the changelog, and the pages of all commanders and units. Their numbers
come from the game in this folder; with `--published`, those of the current version stay as
they are on the website.

Every language gets the same pages, English at the top and the others in a folder. What is
between {{ and }} in `site/index.html` is translated with `site/<language>.po`, like the texts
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
shutil.copytree(str(ROOT / "site"), str(out), ignore=shutil.ignore_patterns("texts.json", "*.po", ".gdignore"))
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


def home(pages):
    text = re.sub(r"\{\{(.+?)\}\}", lambda match: pages.t(match[1]), (ROOT / "site/index.html").read_text(encoding="utf-8"))
    parts = {
        "changelog": changelog(pages.language),
        "commanders": pages.commander_cards(),
        "commander count": str(len(pages.commanders)),
        "units": pages.unit_strip(),
        "alternates": pages.alternates(""),
        "switch": pages.switch(""),
    }
    for name, part in parts.items():
        text = text.replace(f"<!-- {name} -->", part)
    text = text.replace('<html lang="en">', f'<html lang="{pages.language}">')
    text = text.replace(f'property="og:url" content="{SITE}"', f'property="og:url" content="{SITE}{folder(pages.language)}"')
    for name in ["style.css", "downloads.js", "language.js"]:
        text = text.replace(f'"{name}"', f'"{changed(name)}"')
    # The files that all languages share.
    return re.sub(r'(src|href|poster)="(?=(images|media)/|(style\.css|\w+\.js)\?)', rf'\1="{pages.up("")}', text)


films = json.loads((MEDIA / "films.json").read_text())
(out / "data").mkdir()
(out / "data/catalog.json").write_text(json.dumps(data, indent=1, ensure_ascii=False), encoding="utf-8")
places, problems = [], []
for language in po.LANGUAGES:
    own = {} if language == "en" else {english: texts[0] for english, texts in po.read(ROOT / f"site/{language}.po").items()}
    texts = po.Texts(language, {**own, **data["translations"].get(language, {})})
    pages = Pages(data, films, changed, texts)
    made = {"index.html": home(pages), "units.html": pages.units_page()}
    made.update((address(unit), pages.commander_page(unit)) for unit in pages.commanders)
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
