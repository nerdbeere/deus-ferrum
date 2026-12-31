"""Reads translations: PO files, in which the English text is the key."""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# As in `game/language.gd`. English is in the code and needs no file.
LANGUAGES = {"en": "English", "de": "Deutsch"}


class Texts:
    """Gives texts in one language, and remembers which ones are missing or were used."""

    def __init__(self, language, known):
        self.language = language
        self.known = known
        self.missing = {}
        self.used = set()

    def __call__(self, text):
        if self.language == "en":
            return text
        self.used.add(text)
        if text not in self.known:
            self.missing[text] = True
        return self.known.get(text, text)


def read(path):
    """English text to a list: the translation, and the plural if there is one."""
    entries, texts, field = {}, {}, ""

    def finish():
        if texts.get("msgid"):
            if texts["msgid"] in entries:
                raise SystemExit(f"{path}: twice: {texts['msgid']!r}")
            entries[texts["msgid"]] = [text for name, text in texts.items() if name.startswith("msgstr")]
            if "msgid_plural" in texts:
                entries[texts["msgid_plural"]] = entries[texts["msgid"]]
        texts.clear()

    for number, line in enumerate(Path(path).read_text(encoding="utf-8").splitlines(), 1):
        if not line or line.startswith("#"):
            continue
        match = re.fullmatch(r'(?:(msgid|msgid_plural|msgstr(?:\[\d\])?) )?(".*")', line)
        if not match:
            raise SystemExit(f"{path}:{number}: cannot read this line")
        if match[1] == "msgid":
            finish()
        field = match[1] or field
        texts[field] = texts.get(field, "") + json.loads(match[2])
    finish()
    return entries
