"""Everything the website tells about commanders and units, taken from the game itself:
numbers from the simulation, names and texts from its interface.
"""

import json
import re
import subprocess

import po
from po import ROOT

# Walls that Barrow builds, and works, which only stand in the base: nothing to tell about them.
SCENERY = {"Scrap", "BotWorks", "TankWorks", "AirWorks"}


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


def add_tree_texts(units):
    """Names and effects of the specializations, as `techs.gd` puts them together."""
    source = (ROOT / "game/units/techs.gd").read_text()

    def block(start, end):
        return re.search(re.escape(start) + r"(.*?)^\t*" + re.escape(end), source, flags=re.M | re.S)[1]

    def strings(text):
        return [string.replace("\\n", "\n") for string in re.findall(r'"(.*?)"', text)]

    def by_kind(text):
        return {camel(constant): strings(line) for constant, line in re.findall(r"GameSim\.(\w+): (.*),$", text, flags=re.M)}

    names, skills = by_kind(block("const NAMES := {", "}")), by_kind(block("const SKILLS := {", "}"))
    titles = strings(block("const BOONS: Array[String] = [", "]"))
    effects = strings(block("var boons: Array[String] = [", "]"))
    more = by_kind(block("var units := {", "}"))
    now_and_then = {line.split()[1]: line.replace("%d", "%s") for line in strings(source) if re.match(r"A \w+ with .+ waves?, for nothing", line)}

    def describe(boon, unit, is_own):
        """A text, and the number in it if there is one."""
        name, amount = boon["boon"], boon["amount"]
        if name == "Skill":
            return [skills[unit][1], None]
        if name == "Extra" and is_own:
            return ["A larger squad in each wave", None]
        if name == "Extra":
            return [now_and_then[boon["unit"]], round(1 / amount)] if amount < 1 else [more[boon["unit"]][0], amount]
        if name == "Poach":
            return [effects[boon["number"]], None]
        return [effects[boon["number"]], amount if name in ("Ember", "Slow") else round(amount * 100)]

    for unit in units.values():
        for name, one in zip(names.get(unit["id"], []), (unit["commander"] or {}).get("specializations", [])):
            one["name"] = name
            for choice in (choice for fork in one["forks"] for choice in fork):
                first = choice["boons"][0]
                choice["name"] = skills[one["unit"]][0] if first["boon"] == "Skill" else titles[first["number"]]
                choice["lines"] = [describe(boon, one["unit"], choice["is_own"]) for boon in choice["boons"]]


def texts_of(units):
    """Everything in English that comes from the game. Names of commanders stay as they are."""
    for unit in units:
        commander = unit["commander"]
        yield from [unit.get("text"), None if commander else unit.get("name")]
        yield from (fact["name"] for fact in unit["facts"])
        if commander:
            yield commander["title"]
            yield from (fact["name"] for fact in commander["attack"])
            for one in commander["specializations"]:
                yield one["name"]
                for choice in (choice for fork in one["forks"] for choice in fork):
                    yield choice["name"]
                    yield from (text for text, _ in choice["lines"])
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
            known[english.replace("%d", "%s")] = text.replace("%d", "%s")
        texts = po.Texts(language, known)
        result[language] = {text: texts(text) for text in texts_of(units) if text}
        if texts.missing:
            raise SystemExit(f"No {po.LANGUAGES[language]} in site/{language}.po or the game for:\n" + "\n".join(texts.missing))
    return result


def from_game():
    """From the files of this folder."""
    catalog = from_simulation()
    for number, unit in enumerate(catalog["units"]):
        unit["number"] = number
    catalog["units"] = [unit for unit in catalog["units"] if unit["id"] not in SCENERY]
    units = {unit["id"]: unit for unit in catalog["units"]}
    add_unit_texts(units)
    add_commander_texts(units)
    add_tree_texts(units)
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
    catalog["units"] = [unit for unit in catalog["units"] if unit["id"] not in SCENERY]
    texts = json.loads((ROOT / "site/texts.json").read_text())
    own = {one["unit"] for unit in catalog["units"] for one in (unit["commander"] or {}).get("specializations", [])}
    for unit in catalog["units"]:
        name = unit["id"]
        extra = texts["commanders" if unit["commander"] else "units"].get(name, {} if name in own else None)
        if extra is None:
            raise SystemExit(f"site/texts.json says nothing about {name}.")
        unit.update(extra)
        if not unit.get("name") or not unit.get("text"):
            raise SystemExit(f"{name} has no name or text, neither in the game nor in site/texts.json.")
    catalog["cults"] = texts["cults"]
    saints = [name for cult in texts["cults"] for name in cult["saints"]]
    if sorted(saints) != sorted(unit["id"] for unit in catalog["units"] if unit["commander"]):
        raise SystemExit("Every commander needs exactly one cult in site/texts.json.")
    return catalog
