"""Checks the translations of the game: python3 tools/translations.py

Fails if a text has no translation, if a translation belongs to no text any more, if its
%s and %d are different ones, or if a text with something filled in is used without `tr`.
It also compares the changelogs. The website checks its own texts, see tools/website.py.
"""

import json
import re
import sys

import po
from po import ROOT

# Literals that look like texts, but are not.
NOT_TEXTS = {
    # Names that are the same in every language.
    "Kiln", "Barrow", "Shrike", "Paragon", "Tempest", "Toll", "Brood",
    "English", "Deutsch", "Cmd", "ABCDE", "VSync", "Godot Engine\n\n",
    # For the engine and the system.
    "World", "Interface", "Voices", "macOS", "Windows",
    "Teko", "BarlowCondensed", "Bypass", "Hidden",
}
# Files whose literals are never shown.
SILENT = ["audio/sounds.gd", "ui/style.gd", "units/commander_preview.gd"]
# Names of keys that the engine gives, and that can be bound to an action.
KEYS = ["Space", "Tab", "Enter", "Backspace", "Delete", "Insert", "Home", "End", "PageUp", "PageDown", "CapsLock"]
RUST = ["net/src/protocol.rs", "net/src/rooms.rs", "net/src/server.rs", "godot/src/session.rs"]
PLACEHOLDER = re.compile(r"%(?:\.\d)?[sdf%]")


def literals(source):
    """Every string of a script, with its line and what stands before it."""
    pattern = r'"""(?:.|\n)*?"""|"(?:\\.|[^"\\\n])*"|#[^\n]*'
    for match in re.finditer(pattern, source):
        if match[0].startswith('"') and not match[0].startswith('"""'):
            line = source.count("\n", 0, match.start()) + 1
            yield json.loads(match[0]), line, source[max(0, match.start() - 60):match.start()]


def is_text(text, before):
    if text in NOT_TEXTS or re.search(r'(?:load\(|get_stylebox\(|get_node\()$', before):
        return False
    letters = PLACEHOLDER.sub("", text)
    if "://" in text or "/bin" in text or text.startswith(("-", "/", ".", "$")) or not re.search("[A-Za-z]{2}", letters):
        return False
    is_shown = re.search(r"\btr(_n)?\([^()]*$|\bStyle\.(label|title|heading|button|entry)\($|\b(tooltip_|placeholder_)?text = $", before)
    return letters[0].isupper() or " " in letters.strip() or bool(is_shown)


def texts_of_game():
    found, problems = {}, []
    for path in sorted((ROOT / "game").rglob("*.gd")):
        name = path.relative_to(ROOT / "game").as_posix()
        if name in SILENT:
            continue
        for text, line, before in literals(path.read_text(encoding="utf-8")):
            if not is_text(text, before):
                continue
            place = f"game/{name}:{line}"
            found.setdefault(text, place)
            # The label only sees the finished text, for which there is no translation.
            is_filled_in = PLACEHOLDER.search(text) and name != "language.gd"
            if is_filled_in and not re.search(r"\btr(_n)?\((\"[^\"]*\", )?$", before):
                problems.append(f"{place}: needs tr(): {text!r}")
    return found, problems


def texts_of_rust():
    found = {}
    for name in RUST:
        source = (ROOT / "rust" / name).read_text(encoding="utf-8").split("#[cfg(test)]")[0]
        for match in re.finditer(r'"([A-Z](?:\\.|[^"\\])* (?:\\.|[^"\\])*(?:\.|\{\w+\}))"', source):
            text = re.sub(r"\{\w+\}", "%s", match[1])
            found.setdefault(text, f"rust/{name}:{source.count(chr(10), 0, match.start()) + 1}")
    # The values in the tooltips, see `catalog.rs`.
    for path in sorted((ROOT / "rust/sim/src").glob("*.rs")):
        for match in re.finditer(r'Fact::(?:new|share)\(\s*"([^"]+)"', path.read_text(encoding="utf-8")):
            found.setdefault(match[1], f"rust/sim/src/{path.name}")
    bridge = (ROOT / "rust/godot/src/lib.rs").read_text(encoding="utf-8")
    for match in re.finditer(r'\b(?:fact|plain)\("([^"]+)"', bridge):
        found.setdefault(match[1], "rust/godot/src/lib.rs")
    maps = (ROOT / "rust/sim/src/maps.rs").read_text(encoding="utf-8")
    for match in re.finditer(r'^\s+name: "(.+)",', maps, flags=re.M):
        found[match[1]] = "rust/sim/src/maps.rs"
    return found


def check_game(language):
    game, problems = texts_of_game()
    rust = texts_of_rust()
    filled_in = {text for text, place in game.items() if place.startswith("game/language.gd")}
    for text in sorted(filled_in - rust.keys()):
        problems.append(f"game/language.gd: the server does not say this any more: {text!r}")
    for text, place in rust.items():
        if "%s" in text and text not in filled_in:
            problems.append(f"{place}: is missing in Language.FILLED_IN: {text!r}")
    texts = {**rust, **game, **{key: "the engine" for key in KEYS}}
    file = f"game/locale/{language}.po"
    translations = po.read(ROOT / file)
    for text, place in texts.items():
        if not all(translations.get(text, [""])):
            problems.append(f"{place}: no translation in {file}: {text!r}")
    for text, versions in translations.items():
        if text not in texts:
            problems.append(f"{file}: belongs to no text any more: {text!r}")
        for version in versions:
            if PLACEHOLDER.findall(text) != PLACEHOLDER.findall(version):
                problems.append(f"{file}: other placeholders than in English: {version!r}")
    return problems


def check_changelog(language):
    """Both have to tell the same: the same versions, with as many entries of each kind."""
    def shape(name):
        parts = re.split(r"^## ", (ROOT / name).read_text(encoding="utf-8"), flags=re.M)[1:]
        return {part.split()[0]: re.findall(r"^(#+|\s*-)", part, flags=re.M) for part in parts}

    name = f"CHANGELOG.{language}.md"
    english, other = shape("CHANGELOG.md"), shape(name)
    return [f"{name}: {version} differs from CHANGELOG.md" for version in {**english, **other} if english.get(version) != other.get(version)]


if __name__ == "__main__":
    all_problems = [problem for language in po.LANGUAGES if language != "en" for problem in check_game(language) + check_changelog(language)]
    if all_problems:
        sys.exit("\n".join(all_problems))
    print("All texts are translated.")
