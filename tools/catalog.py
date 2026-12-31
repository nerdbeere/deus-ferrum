"""Everything the website tells about commanders and units, taken from the game itself:
numbers from the simulation, names and texts from its interface.
"""

import json
import re
import subprocess

import po
from po import ROOT


def camel(constant):
    """ANTI_ARMOR in the interface is AntiArmor in the simulation."""
    return "".join(word.capitalize() for word in constant.split("_"))


def split_tip(tip):
    """Tooltips are a name and a text, broken into lines for the game."""
    name, _, text = tip.replace("\\n", "\n").partition("\n")
    return re.sub(r" \((passive|ultimate|passiv|ultimativ)\)$", "", name), " ".join(text.split())


def from_simulation():
    command = ["cargo", "run", "--quiet", "--locked", "--manifest-path", "rust/Cargo.toml", "-p", "hb-sim", "--example", "catalog"]
    return json.loads(subprocess.check_output(command, cwd=str(ROOT)))


def add_commander_texts(units):
    source = (ROOT / "game/units/commanders.gd").read_text()
    parts = re.split(r"^\tGameSim\.(\w+): \{$", source, flags=re.M)
    for constant, part in zip(parts[1::2], parts[2::2]):
        commander = units[camel(constant)]["commander"]
        tips = [split_tip(tip) for tip in re.findall(r'^\t+"tip": "(.*)",$', part, flags=re.M)]
        if len(tips) != 5:
            raise SystemExit(f"commanders.gd: {constant} has {len(tips)} tips instead of 5.")
        unit = units[camel(constant)]
        unit["name"] = re.search(r'"name": "(.+)"', part)[1]
        unit["text"] = re.search(r'"summary": "(.+)"', part)[1]
        commander["title"] = re.search(r'"title": ".+, (.+)"', part)[1]
        commander["passive"] = {"name": tips[0][0], "text": tips[0][1], "facts": commander["passive"]}
        for ability, (name, text) in zip(commander["abilities"], tips[1:]):
            ability.update(name=name, text=text)


def add_unit_texts(units):
    source = (ROOT / "game/hud/hud.gd").read_text()
    tips = re.search(r"^const TIPS := \{\n(.*?)^\}", source, flags=re.M | re.S)[1]
    for constant, tip in re.findall(r'GameSim\.(\w+): "(.*)",', tips):
        units[camel(constant)]["name"], units[camel(constant)]["text"] = split_tip(tip)


def texts_of(units):
    """Everything in English that comes from the game. Names of commanders stay as they are."""
    for unit in units:
        commander = unit["commander"]
        yield from [unit.get("text"), None if commander else unit.get("name")]
        yield from (fact["name"] for fact in unit["facts"])
        if commander:
            yield commander["title"]
            yield from (fact["name"] for fact in commander["attack"])
            for part in [commander["passive"], *commander["abilities"]]:
                yield from [part["name"], part["text"]]
                yield from (fact["name"] for fact in part["facts"])


def translations(units):
    """For every other language, what the texts above are called there. They are published
    with the numbers, because the texts of the game change as well."""
    result = {}
    for language in po.LANGUAGES:
        if language == "en":
            continue
        known = {english: texts[0] for english, texts in po.read(ROOT / f"site/{language}.po").items()}
        for english, (text, *_) in po.read(ROOT / f"game/locale/{language}.po").items():
            # The website shows "Kiln, the Walking Foundry" without the name.
            if re.match(r"\w+, the ", english):
                known[english.partition(", ")[2]] = text.partition(", ")[2]
            known.update(zip(split_tip(english), split_tip(text)))
            known[english] = text
        texts = po.Texts(language, known)
        result[language] = {text: texts(text) for text in texts_of(units) if text}
        if texts.missing:
            raise SystemExit(f"No {po.LANGUAGES[language]} in site/{language}.po or the game for:\n" + "\n".join(texts.missing))
    return result


def from_game():
    """From the files of this folder."""
    catalog = from_simulation()
    units = {unit["id"]: unit for unit in catalog["units"]}
    add_unit_texts(units)
    add_commander_texts(units)
    return catalog


def from_website(version):
    """What is already published for this version, or `None`. While the game changes, the
    website keeps showing the numbers that everybody plays with."""
    answer = subprocess.run(["git", "show", "origin/gh-pages:data/catalog.json"], cwd=str(ROOT), capture_output=True)
    catalog = json.loads(answer.stdout) if answer.returncode == 0 else {}
    return catalog if catalog.get("version") == version else None


def load(version, is_published):
    """With the texts that only the website has. Fails if one is missing."""
    catalog = is_published and from_website(version) or from_game()
    if "translations" not in catalog:
        catalog["translations"] = translations(catalog["units"])
    texts = json.loads((ROOT / "site/texts.json").read_text())
    for number, unit in enumerate(catalog["units"]):
        name = unit["id"]
        extra = texts["commanders" if unit["commander"] else "units"].get(name)
        if extra is None:
            raise SystemExit(f"site/texts.json says nothing about {name}.")
        unit.update(extra)
        unit["number"] = number
        if not unit.get("name") or not unit.get("text"):
            raise SystemExit(f"{name} has no name or text, neither in the game nor in site/texts.json.")
    return catalog
