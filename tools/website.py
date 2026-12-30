"""Puts the website together: python3 tools/website.py <output folder>

Takes `site/`, adds fonts and logos from `brand/`, and the published part of CHANGELOG.md.
"""

import hashlib
import html
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
out = Path(sys.argv[1])
if out.exists():
    shutil.rmtree(str(out))
shutil.copytree(str(ROOT / "site"), str(out))
shutil.copytree(str(ROOT / "brand/fonts"), str(out / "fonts"))
for name in ["wordmark", "emblem", "icon"]:
    shutil.copy(str(ROOT / f"brand/{name}.svg"), str(out / "images"))
# Otherwise GitHub would run it through Jekyll.
(out / ".nojekyll").touch()


def inline(text):
    return re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", html.escape(text, quote=False))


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
page = out / "index.html"
text = page.read_text().replace("<!-- changelog -->", "\n".join(versions))
for name in ["style.css", "downloads.js"]:
    # Browsers keep these files; a new address makes them load a changed one.
    text = text.replace(f'"{name}"', f'"{name}?{hashlib.sha256((out / name).read_bytes()).hexdigest()[:8]}"')
page.write_text(text)
