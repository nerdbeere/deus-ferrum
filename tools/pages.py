"""The pages of the website that are made from the catalog: one for each commander, and all units."""

import json
import math
from html import escape

from po import LANGUAGES

SITE = "https://deusferrum.dev/"
KEYS = "QWER"
AIMS = {
    "line": "Aimed: a line",
    "dash": "Aimed: a direction",
    "around": "Around the commander",
    "area": "Aimed: a place",
    "leap": "Aimed: a place to land",
}
FLIGHTS = {
    "beam": "Beam, hits at once",
    "bullet": "Shell, can miss",
    "rocket": "Rocket, can miss",
    "homing": "Follows its target",
    "arc": "High arc, over obstacles",
}
GROUPS = {"commander": "Commanders", "army": "Army", "building": "Buildings", "retired": "Not in the game right now"}
# Against whom the unit pages say how a fight on paper ends.
TARGETS = ["Bot", "AntiArmor", "Tank", "Artillery", "Wasp", "Colossus", "Bastion"]


def folder(language):
    """Where the pages of a language are."""
    return "" if language == "en" else f"{language}/"


def with_unit(text, unit):
    return text + (unit if unit == "%" else f" {unit}" if unit else "")


def group(unit):
    if unit["is_commander"]:
        return "commander"
    if unit.get("is_retired"):
        return "retired"
    return "army" if unit["is_mobile"] else "building"


def damage_per_second(unit):
    weapon = unit["weapon"]
    return weapon["damage"] / weapon["reload"] if weapon else 0.0


def address(unit):
    """From the top folder of a language."""
    return f"commanders/{unit['id'].lower()}.html" if unit["is_commander"] else f"units.html#{unit['id'].lower()}"


def rows(pairs):
    return "".join(f"<div><dt>{escape(name)}</dt><dd>{value}</dd></div>" for name, value in pairs)


class Pages:
    """In one language. `texts` gives the texts in it."""

    def __init__(self, catalog, films, changed, texts):
        self.catalog = catalog
        self.films = films
        self.version = catalog["version"]
        # Address of a file with a mark that changes with its content.
        self.changed = changed
        self.t = texts
        self.language = texts.language
        self.units = catalog["units"]
        self.by_id = {unit["id"]: unit for unit in self.units}
        self.commanders = [unit for unit in self.units if unit["is_commander"]]

    # ------------------------------------------------------------- numbers and names

    def number(self, value):
        """1800 becomes 1,800 and 0.55 stays. In German, they are 1.800 and 0,55."""
        if abs(value) >= 100 or abs(value - round(value)) < 0.005:
            text = f"{round(value):,}"
        else:
            text = f"{value:.2f}".rstrip("0") if abs(value) < 2 else f"{value:.1f}".rstrip("0").rstrip(".")
        return text.translate(str.maketrans(",.", ".,")) if self.language == "de" else text

    def ranked(self, values, unit=""):
        """The value of every rank."""
        texts = [self.number(value) for value in values]
        if len(set(texts)) == 1:
            return with_unit(texts[0], unit)
        return "<i>/</i>".join(f"<span>{text}</span>" for text in texts) + (f"&nbsp;{unit}" if unit else "")

    def fact_rows(self, facts, ranks):
        pairs = []
        for fact in facts:
            values = [fact["value"] * (rank["power"] if fact["grows"] else 1.0) for rank in ranks]
            if fact["unit"] == "drones":
                pairs.append((self.t(fact["name"]), self.ranked([math.floor(value + 0.5) for value in values])))
            else:
                pairs.append((self.t(fact["name"]), self.ranked(values, fact["unit"])))
        return pairs

    def between(self, low, high):
        return self.t("{low} to {high}").format(low=self.number(low), high=self.number(high))

    def name(self, unit):
        """Commanders have the same name everywhere."""
        return unit["name"] if unit["is_commander"] else self.t(unit["name"])

    # ------------------------------------------------------------------ every page

    def up(self, path):
        """From a page to the top folder of the website, for pictures and other languages."""
        return "../" * (folder(self.language) + path).count("/")

    def alternates(self, path):
        """Tells browsers and search engines where the same page is in other languages."""
        links = [f'<link rel="canonical" href="{SITE}{folder(self.language)}{path}">']
        links += [f'<link rel="alternate" hreflang="{language}" href="{SITE}{folder(language)}{path}">' for language in LANGUAGES]
        links.append(f'<link rel="alternate" hreflang="x-default" href="{SITE}{path}">')
        return "\n".join(links)

    def switch(self, path):
        """Links to the same page in every other language, each named in that language."""
        return "".join(
            f'<a href="{(self.up(path) + folder(language) + path) or "./"}" hreflang="{language}" lang="{language}">{name}</a>'
            for language, name in LANGUAGES.items()
            if language != self.language
        )

    def page(self, title, description, path, body):
        t, up = self.t, self.up(path)
        home = "../" * path.count("/")
        return f"""<!doctype html>
<html lang="{self.language}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{escape(title)}</title>
<meta name="description" content="{escape(description)}">
<meta property="og:title" content="{escape(title)}">
<meta property="og:description" content="{escape(description)}">
<meta property="og:image" content="{SITE}images/share.jpg">
<meta property="og:url" content="{SITE}{folder(self.language)}{path}">
{self.alternates(path)}
<script src="{up}{self.changed('language.js')}"></script>
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#0b0a0c">
<link rel="icon" href="{up}images/icon.svg" type="image/svg+xml">
<link rel="stylesheet" href="{up}{self.changed('style.css')}">
</head>
<body>
<header class="bar">
	<a class="home" href="{home}index.html"><img src="{up}images/wordmark.svg" alt="Deus Ferrum" width="182" height="40"></a>
	<nav>
		<a href="{home}index.html#commanders">{t("Commanders")}</a>
		<a href="{home}units.html">{t("Units")}</a>
		<a href="{home}index.html#changelog">{t("Changelog")}</a>
		<a class="get" href="{home}index.html#download">{t("Download")}</a>
		{self.switch(path)}
	</nav>
</header>
{body}
<footer>
	<img src="{up}images/emblem.svg" alt="" width="72" height="72" loading="lazy">
	<p><a href="{home}index.html">{t("Home")}</a> <a href="https://github.com/nerdbeere/deus-ferrum">{t("Source code")}</a> <a href="https://github.com/nerdbeere/deus-ferrum/issues">{t("Report a problem")}</a></p>
	<p class="dim">{t("All numbers come from version {version} of the game.").format(version=self.version)}</p>
</footer>
<script src="{up}{self.changed('catalog.js')}"></script>
</body>
</html>
"""

    # ------------------------------------------------------------------ home page

    def commander_cards(self):
        cards = []
        for unit in self.commanders:
            name = unit["id"].lower()
            cards.append(f"""<a class="card" href="commanders/{name}.html" style="--own: {unit['color']}">
	<img src="{self.up('')}{self.portrait(unit)}" alt="" loading="lazy">
	<h3>{escape(unit['name'])}</h3>
	<p class="role">{escape(self.t(unit['commander']['title']))}</p>
	<p>{escape(self.t(unit['text']))}</p>
	<p class="more">{self.t("Stats and abilities")}</p>
</a>""")
        return "\n".join(cards)

    def unit_strip(self):
        army = [unit for unit in self.units if group(unit) in ("army", "building")]
        return "\n".join(
            f'<a href="{address(unit)}"><img src="{self.up("")}media/units/{unit["number"]}.webp" alt="" loading="lazy"><span>{escape(self.name(unit))}</span></a>'
            for unit in army
        )

    def portrait(self, unit):
        """The painted look if there is one, or the one from the game."""
        own = f"images/{unit['id'].lower()}.webp"
        return own if self.changed(own) else f"media/units/{unit['number']}.webp"

    # ----------------------------------------------------------------- commanders

    def commander_page(self, unit):
        t = self.t
        place = self.commanders.index(unit)
        before, after = self.commanders[place - 1], self.commanders[(place + 1) % len(self.commanders)]
        name, about, weapon = unit["name"], unit["commander"], unit["weapon"]
        title = t(about["title"])
        low = unit["id"].lower()
        path = f"commanders/{low}.html"
        up = self.up(path)
        film = self.films[unit["id"]]
        abilities = {key: t(ability["name"]) for key, ability in zip(KEYS, about["abilities"])}
        tips = "".join(f"<li>{escape(t(tip).format(**abilities))}</li>" for tip in unit["tips"])
        levels = self.catalog["levels"]
        others = "".join(
            f'<a href="{other["id"].lower()}.html"{" aria-current=page" if other is unit else ""}><img src="{up}images/crests/{other["id"].lower()}.svg" alt="" width="34" height="48">{escape(other["name"])}</a>'
            for other in self.commanders
        )
        against_waves = t("Every level gives one point to improve an ability. Numbers with several values are for rank 1, 2 and so on. In Lanes, abilities do {percent}% of this damage to everyone but commanders, and none to bastions and Cores.")
        body = f"""<main class="commander" style="--own: {unit['color']}">
	<nav class="others" aria-label="{t("All commanders")}">{others}</nav>
	<section class="first">
		<div>
			<p class="role">{escape(title)}</p>
			<h1>{escape(name)}</h1>
			<p class="lead">{escape(t(unit['text']))}</p>
			<blockquote>{escape(t(unit['belief']))}</blockquote>
			<div class="level">
				<label for="level">{t("At level")} <output id="level-shown">1</output></label>
				<input id="level" type="range" min="1" max="{len(levels)}" value="1" data-levels="{escape(json.dumps(levels))}">
			</div>
			<dl class="bars">{self.bars(unit)}</dl>
		</div>
		<img class="portrait" src="{up}{self.portrait(unit)}" alt="{escape(name)}">
	</section>

	<section>
		<h2>{t("In a fight")}</h2>
		<div class="film">
			<video id="film" src="{up}media/films/{low}.mp4" poster="{up}media/films/{low}.webp" width="960" height="540" controls muted loop playsinline preload="none"></video>
			<ol class="keys">{self.film_keys(unit, film, up)}</ol>
		</div>
		<p class="dim">{t("Filmed in the game, in a 2v2 on Ironway.")}</p>
	</section>

	<section id="abilities">
		<h2>{t("Abilities")}</h2>
		<p>{against_waves.format(percent=round(self.catalog['against_waves'] * 100))}</p>
		{self.passive(unit, up)}
		<div class="abilities">{"".join(self.ability(unit, slot, up) for slot in range(4))}</div>
	</section>

	<section class="pair">
		<div>
			<h2>{t("How to play {name}").format(name=escape(name))}</h2>
			<ul class="tips">{tips}</ul>
		</div>
		<div>
			<h2>{t("All numbers")}</h2>
			<dl class="numbers">{rows(self.commander_numbers(unit, weapon))}</dl>
		</div>
	</section>
	<nav class="turn"><a href="{before['id'].lower()}.html">{escape(before['name'])}</a><a href="../units.html">{t("Compare all units")}</a><a href="{after['id'].lower()}.html">{escape(after['name'])}</a></nav>
</main>"""
        head = t("{name}, {title}: stats and abilities | Deus Ferrum").format(name=name, title=title)
        description = t("{text} All stats and abilities of {name} in Deus Ferrum, with film.").format(text=t(unit["text"]), name=name)
        return self.page(head, description, path, body)

    def bars(self, unit):
        """How it compares to the other commanders. Two of them grow with the level."""
        measures = [
            ("Health", "health", lambda one: one["health"], ""),
            ("Damage per second", "damage", damage_per_second, ""),
            ("Range", "", lambda one: one["weapon"]["range"], "m"),
            ("Speed", "", lambda one: one["speed"], "m/s"),
        ]
        text = ""
        for name, grows, value, sign in measures:
            most = max(value(one) for one in self.commanders)
            own = value(unit)
            data = f' data-base="{own}" data-grows="{grows}"' if grows else ""
            text += f'<div><dt>{self.t(name)}</dt><dd><span{data}>{self.number(round(own) if grows else own)}</span>{" " + sign if sign else ""}</dd><meter min="0" max="{most}" value="{own}">{self.number(own)}</meter></div>'
        return text

    def film_keys(self, unit, film, up):
        starts = sorted(film["starts"].items(), key=lambda item: item[1])
        abilities = unit["commander"]["abilities"]
        return "".join(
            f'<li><button type="button" data-start="{start}"><img src="{up}media/icons/{unit["id"].lower()}_{int(slot) + 1}.webp" alt="" width="52" height="52"><span><kbd>{KEYS[int(slot)]}</kbd> {escape(self.t(abilities[int(slot)]["name"]))}</span></button></li>'
            for slot, start in starts
        )

    def passive(self, unit, up):
        passive = unit["commander"]["passive"]
        return f"""<article class="ability passive">
	<img src="{up}media/icons/{unit['id'].lower()}_0.webp" alt="" width="72" height="72" loading="lazy">
	<div><p class="role">{self.t("Passive")}</p><h3>{escape(self.t(passive['name']))}</h3><p>{escape(self.t(passive['text']))}</p></div>
	<dl>{rows(self.fact_rows(passive['facts'], self.catalog['ranks'][:1]))}</dl>
</article>"""

    def ability(self, unit, slot, up):
        t = self.t
        ability = unit["commander"]["abilities"][slot]
        ranks = self.catalog["ranks"][:self.catalog["max_ranks"][slot]]
        pairs = [(t("Cooldown"), self.ranked([ability["cooldown"] * rank["cooldown"] for rank in ranks], "s"))]
        if ability["range"]:
            pairs.append((t("Range"), with_unit(self.number(ability["range"]), "m")))
        if ability["radius"]:
            is_line = ability["aim"] in ("line", "dash")
            pairs.append((t("Width"), with_unit(self.number(ability["radius"] * 2), "m")) if is_line else (t("Radius"), with_unit(self.number(ability["radius"]), "m")))
        pairs += self.fact_rows(ability["facts"], ranks)
        later = ""
        if slot == 3:
            second, third = self.catalog["ultimate_levels"]
            later = f'<p class="dim">{t("Rank 2 from level {second}, rank 3 from level {third}.").format(second=second, third=third)}</p>'
        return f"""<article class="ability">
	<img src="{up}media/icons/{unit['id'].lower()}_{slot + 1}.webp" alt="" width="72" height="72" loading="lazy">
	<div><p class="role"><kbd>{KEYS[slot]}</kbd> {t("Ultimate" if slot == 3 else AIMS[ability['aim']])}</p><h3>{escape(t(ability['name']))}</h3><p>{escape(t(ability['text']))}</p>{later}</div>
	<dl>{rows(pairs)}</dl>
</article>"""

    def commander_numbers(self, unit, weapon):
        t, number = self.t, self.number
        levels = self.catalog["levels"]
        grown = lambda value, what: self.between(round(value), round(value * levels[-1][what]))
        return [
            (t("Health, level 1 to {last}").format(last=len(levels)), grown(unit["health"], "health")),
            (t("Attack damage, level 1 to {last}").format(last=len(levels)), grown(weapon["damage"], "damage")),
            (t("Time between attacks"), f"{number(weapon['reload'])} s"),
            (t("Attack range"), f"{number(weapon['range'])} m"),
            *self.fact_rows(unit["commander"]["attack"], self.catalog["ranks"][:1]),
            (t("Health recovered per second"), number(self.catalog["regeneration"])),
            (t("Speed"), f"{number(unit['speed'])} m/s"),
            (t("Sight"), f"{number(unit['sight'])} m"),
            (t("Radar"), f"{number(unit['radar'])} m"),
            (t("Metal in its wreck"), number(unit["wreck"])),
        ]

    # ---------------------------------------------------------------------- units

    def units_page(self):
        t = self.t
        order = list(GROUPS)
        units = sorted(self.units, key=lambda unit: order.index(group(unit)))
        chips = f'<button type="button" data-group="" aria-pressed="true">{t("All")}</button>' + "".join(
            f'<button type="button" data-group="{key}" aria-pressed="false">{t(name)}</button>' for key, name in GROUPS.items()
        )
        heads = [("Unit", "text"), ("Health", "number"), ("Damage", "number"), ("Per second", "number"), ("Range, m", "number"), ("Speed, m/s", "number"), ("Metal", "number")]
        head = "".join(f'<th scope="col" aria-sort="none"><button type="button" data-kind="{kind}">{t(name)}</button></th>' for name, kind in heads)
        details = ""
        for key, name in GROUPS.items():
            members = [unit for unit in units if group(unit) == key and not unit["is_commander"]]
            if members:
                details += f'<h2>{t(name)}</h2><div class="units">{"".join(self.unit_card(unit) for unit in members)}</div>'
        body = f"""<main>
	<section class="first plain">
		<h1>{t("All units")}</h1>
		<p class="lead">{t("Every machine and building with its numbers, straight from version {version} of the game.").format(version=self.version)}</p>
		<div class="tools"><div class="chips" role="group" aria-label="{t("Show")}">{chips}</div><input id="search" type="search" placeholder="{t("Search")}" aria-label="{t("Search units")}"></div>
		<div class="scroll"><table id="units"><thead><tr>{head}</tr></thead><tbody>{"".join(self.unit_row(unit) for unit in units)}</tbody></table></div>
		<p id="nothing" class="dim" hidden>{t("No unit is called that.")}</p>
		<p class="dim">{t("Commanders at level 1. Damage per second is for one target, and only if every shot hits.")}</p>
	</section>
	<section class="details">{details}</section>
</main>"""
        return self.page(t("All units and their numbers | Deus Ferrum"), t("Health, damage, range, speed and price of every unit, commander and building in Deus Ferrum."), "units.html", body)

    def unit_row(self, unit):
        weapon = unit["weapon"]
        cells = [
            None if self.is_untouchable(unit) else unit["health"],
            weapon and weapon["damage"],
            weapon and damage_per_second(unit),
            weapon and weapon["range"],
            unit["speed"] or None,
            unit["metal"],
        ]
        text = "".join(f'<td data-value="{-1 if cell is None else round(cell, 3)}">{"–" if cell is None else self.number(cell)}</td>' for cell in cells)
        name = escape(self.name(unit))
        return f'<tr data-group="{group(unit)}"><th scope="row" data-value="{name}"><a href="{address(unit)}"><img src="{self.up("units.html")}media/units/{unit["number"]}.webp" alt="" loading="lazy">{name}</a></th>{text}</tr>'

    def is_untouchable(self, unit):
        """Works stand in every base, but nobody can hurt them."""
        return bool(unit["works"])

    def unit_card(self, unit):
        t, number = self.t, self.number
        weapon = unit["weapon"]
        pairs = [(t("Health"), t("Cannot be hurt") if self.is_untouchable(unit) else number(unit["health"]))]
        if weapon:
            pairs += [
                (t("Damage"), number(weapon["damage"])),
                (t("Time between shots"), f"{number(weapon['reload'])} s"),
                (t("Damage per second"), number(damage_per_second(unit))),
                (t("Range"), f"{self.between(weapon['min_range'], weapon['range'])} m" if weapon["min_range"] else f"{number(weapon['range'])} m"),
                (t("Shot"), t(FLIGHTS[weapon["flight"]])),
            ]
            if weapon["splash"]:
                pairs.append((t("Explosion"), t("{meters} m around").format(meters=number(weapon["splash"]))))
            if weapon["against_light"] != 1.0:
                pairs.append((t("Against light units"), t("{percent}% damage").format(percent=round(weapon["against_light"] * 100))))
            pairs.append((t("Hits aircraft"), t("Yes" if unit["hits_air"] else "No")))
        if unit["is_mobile"]:
            pairs.append((t("Speed"), f"{number(unit['speed'])} m/s"))
            pairs.append((t("Light unit"), t("Yes" if unit["is_light"] else "No")))
        pairs.append((t("Sight"), f"{number(unit['sight'])} m"))
        if unit["radar"]:
            pairs.append((t("Radar"), f"{number(unit['radar'])} m"))
        pairs += self.fact_rows(unit["facts"], self.catalog["ranks"][:1])
        if unit["works"]:
            pairs += self.works(unit["works"], unit["seconds"])
        elif unit["metal"]:
            pairs.append((t("Worth in metal"), number(unit["metal"])))
            pairs.append((t("Metal in its wreck"), number(unit["wreck"])))
        name = escape(self.name(unit))
        return f"""<article id="{unit['id'].lower()}" class="unit">
	<img src="{self.up("units.html")}media/units/{unit['number']}.webp" alt="{name}" loading="lazy">
	<div><h3>{name}</h3><p class="role">{escape(t(unit['source']))}</p><p>{escape(t(unit['text']))}</p></div>
	<dl>{rows(pairs)}</dl>
	{self.fights(unit) if weapon else ""}
</article>"""

    def works(self, works, seconds):
        def crew(names):
            counts = {name: names.count(name) for name in dict.fromkeys(names)}
            return ", ".join(f"{count} × {self.name(self.by_id[name])}" for name, count in counts.items())

        t, number = self.t, self.number
        usual, special = crew(works["crews"][0]), crew(works["crews"][2])
        pairs = [(t("Every level adds to each wave"), usual)]
        if special != usual:
            pairs.append((t("To every third wave"), special))
        prices = works["prices"]
        pairs.append((t("Metal for level 1 to {last}, if you upgrade nothing else").format(last=len(prices)), " / ".join(number(price) for price in prices)))
        pairs.append((t("Time for each level"), f"{number(seconds)} s"))
        return pairs

    def fights(self, unit):
        """Shots and seconds until one unit has destroyed another, if every shot hits."""
        t = self.t
        weapon = unit["weapon"]
        cells = ""
        for name in TARGETS:
            target = self.by_id[name]
            # Bastions only shoot at what comes to them.
            if not unit["is_mobile"] and not target["is_mobile"]:
                continue
            if target["flies"] and not unit["hits_air"]:
                result = t("never")
            else:
                damage = weapon["damage"] * (weapon["against_light"] if target["is_light"] else 1.0)
                shots = math.ceil(target["health"] / damage)
                result = f"{self.number((shots - 1) * weapon['reload'])} s<small>{shots} {t('shot' if shots == 1 else 'shots')}</small>"
            cells += f'<li><img src="{self.up("units.html")}media/units/{target["number"]}.webp" alt="" loading="lazy"><span>{escape(self.name(target))}</span><b>{result}</b></li>'
        return f'<div class="fights"><p class="role">{t("Alone, it destroys")}</p><ul>{cells}</ul></div>'
