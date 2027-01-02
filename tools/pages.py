"""The pages of the website that are made from the catalog: one for each commander, the unit
database, and one for each unit. Also what all pages share, such as the menu."""

import json
import math
from html import escape

from po import LANGUAGES

SITE = "https://deusferrum.dev/"
KEYS = "QWER"
AIMS = {
    "line": "Aimed: a line",
    "dash": "Aimed: a line",
    "around": "Around the commander",
    "area": "Aimed: a place",
    "leap": "Aimed: a place to land",
}
# The circle that the game draws for these is the length of the wall, or the length of the fire.
WALLS = {"LightWall", "ScrapWall"}
CONES = {"Breath"}
AHEAD = {"Breath", "Hammer"}
# Gone with its first hit.
BURSTS = {"Stoker"}
FLIGHTS = {
    "beam": "Beam, hits at once",
    "bullet": "Shell, can miss",
    "rocket": "Rocket, can miss",
    "homing": "Follows its target",
    "arc": "High arc, over obstacles",
}
GROUPS = {"commander": "Commanders", "army": "Army", "saint": "Units of the saints", "building": "Buildings", "retired": "Not in the game right now"}
# What the database compares: its name in the page, its title, and its unit.
MEASURES = [
    ("health", "Health", ""),
    ("damage", "Damage", ""),
    ("dps", "Damage per second", ""),
    ("range", "Range", "m"),
    ("speed", "Speed", "m/s"),
    ("metal", "Metal", ""),
]
# Against whom the unit pages say how a fight on paper ends.
TARGETS = ["Bot", "Tank", "Artillery", "Breaker", "Warden", "Colossus", "Bastion"]


def folder(language):
    """Where the pages of a language are."""
    return "" if language == "en" else f"{language}/"


def with_unit(text, unit):
    return text + (unit if unit == "%" else f" {unit}" if unit else "")


def specializations(unit):
    """Of a commander. Numbers from before they came have none."""
    return unit["commander"].get("specializations", [])


def group(unit):
    if unit["is_commander"]:
        return "commander"
    if unit.get("is_retired"):
        return "retired"
    if unit.get("saint"):
        return "saint"
    return "army" if unit["is_mobile"] else "building"


def damage_per_second(unit):
    weapon = unit["weapon"]
    return weapon["damage"] / weapon["reload"] if weapon else 0.0


def address(unit):
    """From the top folder of a language."""
    return f"{'commanders' if unit['is_commander'] else 'units'}/{unit['id'].lower()}.html"


def rows(pairs):
    return "".join(f"<div><dt>{escape(name)}</dt><dd>{value}</dd></div>" for name, value in pairs)


class Pages:
    """In one language. `texts` gives the texts in it."""

    def __init__(self, catalog, changed, texts):
        self.catalog = catalog
        self.version = catalog["version"]
        # Address of a file with a mark that changes with its content.
        self.changed = changed
        self.t = texts
        self.language = texts.language
        self.units = catalog["units"]
        self.by_id = {unit["id"]: unit for unit in self.units}
        self.commanders = [unit for unit in self.units if unit["is_commander"]]
        for saint in self.commanders:
            for one in specializations(saint):
                self.by_id[one["unit"]].update(saint=saint["id"], specialization=one["name"])
        self.cult_of = {name: cult for cult in catalog["cults"] for name in cult["saints"]}
        self.squads = {squad["unit"]: squad for squad in catalog.get("army", [])}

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
            if fact["unit"] in ("drones", "traps"):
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
        """A menu with the same page in every language, each named in that language."""
        links = "".join(
            f'<li><a href="{(self.up(path) + folder(language) + path) or "./"}" hreflang="{language}" lang="{language}"{" aria-current=true" if language == self.language else ""}>{name}<span>{language.upper()}</span></a></li>'
            for language, name in LANGUAGES.items()
        )
        return f"""<details class="language">
		<summary aria-label="{self.t("Language")}: {LANGUAGES[self.language]}"><svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true"><path d="M12 2.5 20.2 7.2v9.6L12 21.5 3.8 16.8V7.2ZM12 2.5c-5 5-5 14 0 19M12 2.5c5 5 5 14 0 19M3.8 9h16.4M3.8 15h16.4" fill="none" stroke="currentColor" stroke-width="1.4"/></svg>{self.language.upper()}</summary>
		<ul>{links}</ul>
	</details>"""

    def header(self, path, section):
        t, up, home = self.t, self.up(path), "../" * path.count("/")

        def link(address, name, key):
            return f'<a href="{home}{address}"{" aria-current=page" if key == section else ""}>{t(name)}</a>'

        def panel(name, kind, content):
            return f'<button class="unfold" type="button" aria-expanded="false" aria-label="{t(name)}"></button><div class="panel {kind}">{content}</div>'

        saints = "".join(
            f'<a href="{home}{address(unit)}" style="--own: {unit["color"]}"><img src="{up}images/crests/{unit["id"].lower()}.svg" alt="" width="50" height="70" loading="lazy"><b>{escape(unit["name"])}</b><small>{escape(t(unit["commander"]["title"]))}</small></a>'
            for unit in self.commanders
        )
        machines = "".join(
            f'<a href="{home}{address(unit)}">{self.picture(unit, up)}<b>{escape(self.name(unit))}</b></a>'
            for unit in self.in_game() if group(unit) != "saint"
        )
        return f"""<header class="top">
	<a class="home" href="{home}index.html"><img src="{up}images/emblem.svg" alt="" width="46" height="46"><img src="{up}images/wordmark.svg" alt="Deus Ferrum" width="182" height="22"></a>
	<nav id="menu" aria-label="{t("Main menu")}">
		<ul>
			<li>{link("lore.html", "The world", "lore")}</li>
			<li class="folds">{link("index.html#commanders", "Commanders", "commanders")}{panel("Show the commanders", "saints", saints)}</li>
			<li class="folds">{link("units.html", "Units", "units")}{panel("Show the units", "machines", machines)}</li>
			<li>{link("technology.html", "Technology", "technology")}</li>
			<li>{link("index.html#changelog", "Changelog", "changelog")}</li>
		</ul>
		<a class="get" href="{home}index.html#download">{t("Download")}</a>
	</nav>
	{self.switch(path)}
	<button class="burger" type="button" aria-expanded="false" aria-controls="menu" aria-label="{t("Main menu")}"><i></i><i></i><i></i></button>
</header>"""

    def footer(self, path):
        t, up, home = self.t, self.up(path), "../" * path.count("/")
        github = "https://github.com/nerdbeere/deus-ferrum"
        columns = [
            ("The game", [("index.html#trailer", "Trailer"), ("index.html#lanes", "How a lane is won"), ("index.html#install", "Install"), ("index.html#changelog", "Changelog")]),
            ("The war", [("lore.html", "The world"), ("index.html#commanders", "Commanders"), ("units.html", "All units")]),
            ("Behind it", [("technology.html", "Technology"), (github, "Source code"), (f"{github}/releases", "All versions"), (f"{github}/issues", "Report a problem"), ("privacy.html", "Performance data")]),
        ]
        lists = "".join(
            f"<div><h2>{t(title)}</h2><ul>" + "".join(f'<li><a href="{place if "://" in place else home + place}">{t(name)}</a></li>' for place, name in links) + "</ul></div>"
            for title, links in columns
        )
        return f"""<footer>
	<div class="columns"><img src="{up}images/emblem.svg" alt="" width="120" height="120" loading="lazy">{lists}</div>
	<p class="dim">{t("Made with Godot and Rust. Nothing is wasted. Nothing is forgiven.")}<br>{t("All numbers come from version {version} of the game.").format(version=self.version)}</p>
</footer>"""

    def page(self, title, description, path, body, section="", scripts=()):
        """`section` is the entry of the menu that this page belongs to."""
        up = self.up(path)
        tags = "\n".join(f'<script src="{up}{self.changed(name)}"></script>' for name in ["site.js", *scripts])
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
<meta name="theme-color" content="#0c0a0a">
<link rel="icon" href="{up}images/icon.svg" type="image/svg+xml">
<link rel="preload" href="{up}fonts/Teko-SemiBold.ttf" as="font" type="font/ttf" crossorigin>
<link rel="preload" href="{up}fonts/BarlowCondensed-Medium.ttf" as="font" type="font/ttf" crossorigin>
<link rel="stylesheet" href="{up}{self.changed('style.css')}">
</head>
<body data-soon="{self.t("In the next version")}">
<a class="skip" href="#content">{self.t("Go to the content")}</a>
{self.header(path, section)}
{body}
{self.footer(path)}
{tags}
</body>
</html>
"""

    # ------------------------------------------------------------------ home page

    def commander_stage(self):
        """One commander at a time, large. Without scripts, the crests lead to their pages."""
        t, up = self.t, self.up("")
        stage = "".join(f"""<article class="saint" id="stage-{unit['id'].lower()}" style="--own: {unit['color']}"{" hidden" if number else ""}>
	<div>
		<p class="role">{escape(t(unit['commander']['title']))}</p>
		<h3>{escape(unit['name'])}</h3>
		<blockquote>{escape(t(unit['voice']))}</blockquote>
		<p>{escape(t(unit['text']))}</p>
		<p><a class="button" href="{address(unit)}">{t("Stats and abilities")}</a></p>
	</div>
	{self.figure(unit, up)}
</article>""" for number, unit in enumerate(self.commanders))
        crests = "".join(
            f'<a href="{address(unit)}" data-stage="stage-{unit["id"].lower()}" style="--own: {unit["color"]}"><img src="{up}images/crests/{unit["id"].lower()}.svg" alt="" width="60" height="84" loading="lazy"><span>{escape(unit["name"])}</span></a>'
            for unit in self.commanders
        )
        return f'<div class="stage">{stage}</div>\n<div class="picker" aria-label="{t("Commanders")}">{crests}</div>'

    def cult_rows(self):
        """For the page of the lore: where each cult comes from, and then its saints."""
        t = self.t
        return "\n".join(f"""<section class="saints" id="{cult['id']}">
	<div class="cult reveal">
		<p class="role">{escape(t(cult['home']))}</p>
		<h2>{escape(t(cult['name']))}</h2>
		{"".join(f"<p>{escape(t(text))}</p>" for text in cult['origin'])}
		<blockquote>{escape(t(cult['creed']))}</blockquote>
	</div>
{self.saint_rows([self.by_id[name] for name in cult['saints']])}
</section>""" for cult in self.catalog["cults"])

    def saint_rows(self, saints):
        """Who they are, in the words of the world."""
        t, up = self.t, self.up("")
        return "\n".join(f"""<article class="saint reveal" id="{unit['id'].lower()}" style="--own: {unit['color']}">
	<div>
		<p class="role">{escape(t(unit['commander']['title']))}</p>
		<h3><img src="{up}images/crests/{unit['id'].lower()}.svg" alt="" width="42" height="59" loading="lazy">{escape(unit['name'])}</h3>
		<p>{escape(t(unit['story']))}</p>
		<blockquote>{escape(t(unit['voice']))}</blockquote>
		<p><a href="{address(unit)}">{t("How they fight")}</a></p>
	</div>
	{self.figure(unit, up)}
</article>""" for unit in saints)

    def figure(self, unit, up):
        """The portrait in front of the halo."""
        return f'<div class="figure"><img class="halo" src="{up}images/layers/ring.webp" alt="" width="1200" height="1200" loading="lazy"><img class="portrait" src="{up}{self.portrait(unit)}" alt="{escape(self.name(unit))}" loading="lazy"></div>'

    def in_game(self):
        return [unit for unit in self.units if group(unit) in ("army", "saint", "building")]

    def unit_strip(self):
        return "\n".join(
            f'<a href="{address(unit)}">{self.picture(unit, self.up(""))}<span>{escape(self.name(unit))}</span></a>'
            for unit in self.in_game()
        )

    def loop(self, name, up, still="", words=""):
        """A silent film as the background of a section. `still` is for as long as there is
        no such film."""
        film, poster = f"media/films/{name}.mp4", f"media/films/{name}.webp"
        if not self.changed(film):
            return f'<img class="cover" style="--d: 0.2" src="{up}{still}" alt="{words}" loading="lazy">'
        hint = f'role="img" aria-label="{words}"' if words else 'aria-hidden="true"'
        return f'<video class="cover loop" style="--d: 0.2" src="{up}{self.changed(film)}" poster="{up}{self.changed(poster)}" {hint} muted loop playsinline preload="none"></video>'

    def portrait(self, unit):
        """The painted look if there is one, or the one from the game."""
        own = f"images/{unit['id'].lower()}.webp"
        return own if self.changed(own) else self.picture_of(unit)

    def picture_of(self, unit):
        """From the game. As long as nobody took it, the crest of its saint."""
        own = f"media/units/{unit['number']}.webp"
        if self.changed(own):
            return own
        return f"images/crests/{unit['saint'].lower()}.svg" if unit.get("saint") else "images/emblem.svg"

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
        abilities = {key: t(ability["name"]) for key, ability in zip(KEYS, about["abilities"])}
        tips = "".join(f"<li>{escape(t(tip).format(**abilities))}</li>" for tip in unit["tips"])
        levels = self.catalog["levels"]
        others = "".join(
            f'<a href="{other["id"].lower()}.html"{" aria-current=page" if other is unit else ""}><img src="{up}images/crests/{other["id"].lower()}.svg" alt="" width="34" height="48">{escape(other["name"])}</a>'
            for other in self.commanders
        )
        against_waves = t("Each level brings a point to learn or improve an ability. The higher ranks of Q, W and E need levels {levels}. Numbers with several values are for rank 1, 2 and so on. Abilities do {percent}% of this damage to everyone but commanders, and none to bastions and Cores.")
        each = self.catalog.get("levels_per_rank", 3)
        better = self.listed(1 + each * rank for rank in range(1, self.catalog["max_ranks"][0]))
        body = f"""<main id="content" class="commander" style="--own: {unit['color']}">
	<nav class="others" aria-label="{t("All commanders")}">{others}</nav>
	<section class="first">
		<div>
			<p class="role">{escape(title)}</p>
			<h1>{escape(name)}</h1>
			<blockquote>{escape(t(unit['voice']))}</blockquote>
			<p class="lead">{escape(t(unit['text']))}</p>
			<div class="level">
				<label for="level">{t("At level")} <output id="level-shown">1</output></label>
				<input id="level" type="range" min="1" max="{len(levels)}" value="1" data-levels="{escape(json.dumps(levels))}">
			</div>
			<dl class="bars">{self.bars(unit)}</dl>
		</div>
		{self.figure(unit, up)}
	</section>

	<section class="belief">
		<p class="role">{escape(t(self.cult_of[unit['id']]['name']))}</p>
		<p class="lead">{escape(t(unit['belief']))}</p>
		<p>{escape(t(unit['story']))}</p>
		<p><a href="../lore.html#{self.cult_of[unit['id']]['id']}">{t("Read the lore")}</a></p>
	</section>

	<section class="scene band clip">
		<div class="layers">{self.loop(low, up)}</div>
		<div class="words">
			<p class="role"><kbd>{KEYS[3]}</kbd> {t("Ultimate")}</p>
			<h2>{escape(t(about["abilities"][3]["name"]))}</h2>
			<p class="lead">{escape(t(about["abilities"][3]["text"]))}</p>
		</div>
	</section>

	<section id="abilities">
		<h2>{t("Abilities")}</h2>
		<p>{against_waves.format(levels=better, percent=round(self.catalog['against_waves'] * 100))}</p>
		{self.passive(unit, up)}
		<div class="abilities">{"".join(self.ability(unit, slot, up) for slot in range(4))}</div>
	</section>
	{self.trees(unit, up)}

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
        return self.page(head, description, path, body, "commanders", ["catalog.js"])

    def listed(self, numbers):
        """2, 4, 7 and 10"""
        *most, last = [self.number(number) for number in numbers]
        return self.t("{most} and {last}").format(most=", ".join(most), last=last)

    def trees(self, unit, up):
        """The specializations, each with its unit and the choices in its tree."""
        t, all_ = self.t, specializations(unit)
        if not all_:
            return ""
        levels = self.catalog["fork_levels"]
        intro = t("In a match, you pick one of three. It brings a unit that no other saint has: one squad comes with every wave for nothing. At levels {levels}, you take one of two choices. If you change the specialization, you lose all choices, and no units of it come for {seconds} seconds.")
        trees = "".join(self.tree(one, levels, up) for one in all_)
        return f"""<section id="specializations">
		<h2>{t("Specializations")}</h2>
		<p>{intro.format(levels=self.listed(levels), seconds=self.number(self.catalog["relight_seconds"]))}</p>
		<div class="trees">{trees}</div>
	</section>"""

    def tree(self, one, levels, up):
        t, own = self.t, self.by_id[one["unit"]]

        def line(text, value):
            return escape(t(text) if value is None else t(text) % self.number(value))

        def choice(choice):
            lines = "".join(f"<p>{line(*effect)}</p>" for effect in choice["lines"])
            return f"""<div><h4>{escape(t(choice["name"]))}</h4><p class="dim">{t("Only for this unit" if choice["is_own"] else "For all waves of the team")}</p>{lines}</div>"""

        forks = "".join(
            f'<li><span>{t("Level {level}").format(level=level)}</span><div>{"".join(choice(each) for each in fork)}</div></li>'
            for level, fork in zip(levels, one["forks"])
        )
        return f"""<article class="tree">
	<h3>{escape(t(one["name"]))}</h3>
	<a href="../{address(own)}">{self.picture(own, up)}<b>{escape(self.name(own))}</b></a>
	<p>{escape(t(own["text"]))}</p>
	<ol>{forks}</ol>
</article>"""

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
        name = ability.get("id", "")
        if ability["range"]:
            pairs.append((t("Range"), with_unit(self.number(ability["range"]), "m")))
        if ability["radius"]:
            is_wide = ability["aim"] in ("line", "dash") and name not in AHEAD or name in WALLS
            title = "Width" if is_wide else "Range" if name in CONES else "Radius"
            pairs.append((t(title), with_unit(self.number(ability["radius"] * (2 if is_wide else 1)), "m")))
        pairs += self.fact_rows(ability["facts"], ranks)
        aim = "Aimed: an enemy" if ability.get("needs_victim") else "Ahead of the commander" if name in AHEAD else AIMS[ability["aim"]]
        later = ""
        if slot == 3:
            first, second, third = self.catalog["ultimate_levels"]
            later = f'<p class="dim">{t("From level {first}. Rank 2 from level {second}, rank 3 from level {third}.").format(first=first, second=second, third=third)}</p>'
        return f"""<article class="ability">
	<img src="{up}media/icons/{unit['id'].lower()}_{slot + 1}.webp" alt="" width="72" height="72" loading="lazy">
	<div><p class="role"><kbd>{KEYS[slot]}</kbd> {t("Ultimate" if slot == 3 else aim)}</p><h3>{escape(t(ability['name']))}</h3><p>{escape(t(ability['text']))}</p>{later}</div>
	<dl>{rows(pairs)}</dl>
</article>"""

    def team_rows(self, dealt, taken):
        """How much more or less damage a commander does and takes in team matches."""
        t = self.t
        rows = [(t("Damage in team matches"), dealt), (t("Damage taken in team matches"), taken)]
        signed = lambda factor: f"{round(factor * 100) - 100:+d}%".replace("-", "−")
        return [(name, signed(factor)) for name, factor in rows if factor != 1]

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
            (t("Reclaims within"), f"{number(unit['reclaim'])} m"),
            *self.team_rows(*unit["team_rule"]),
            (t("Radar"), f"{number(unit['radar'])} m"),
            (t("Metal in its wreck"), number(unit["wreck"])),
        ]

    # ---------------------------------------------------------------------- units

    def measured(self, unit):
        """The values of `MEASURES`. `None` if the unit has no such value."""
        weapon = unit["weapon"]
        return {
            "health": unit["health"],
            "damage": weapon and weapon["damage"],
            "dps": damage_per_second(unit) if weapon and unit["id"] not in BURSTS else None,
            "range": weapon and weapon["range"],
            "speed": unit["speed"] or None,
            "metal": unit["metal"],
        }

    def shown(self, value, sign=""):
        return "–" if value is None else with_unit(self.number(value), sign)

    def units_page(self):
        t = self.t
        order = list(GROUPS)
        units = sorted(self.units, key=lambda unit: order.index(group(unit)))
        chips = f'<button type="button" data-group="" aria-pressed="true">{t("All")}</button>' + "".join(
            f'<button type="button" data-group="{key}" aria-pressed="false">{t(name)}</button>' for key, name in GROUPS.items()
        )
        head = f'<th scope="col" aria-sort="none"><button type="button" data-sort="name">{t("Unit")}</button></th>' + "".join(
            f'<th scope="col" aria-sort="none"><button type="button" data-sort="{key}">{t(name)}{f", {sign}" if sign else ""}</button></th>' for key, name, sign in MEASURES
        )
        sorts = f'<option value="">{t("Kind")}</option><option value="name">{t("Name")}</option>' + "".join(
            f'<option value="{key}">{t(name)}</option>' for key, name, _ in MEASURES
        )
        body = f"""<main id="content" class="database">
	<section class="first plain">
		<p class="role">{t("Unit database")}</p>
		<h1>{t("Know every machine")}</h1>
		<p class="lead">{t("Every machine and building with its numbers, straight from version {version} of the game.").format(version=self.version)}</p>
	</section>
	<div class="tools">
		<input id="search" type="search" placeholder="{t("Search")}" aria-label="{t("Search units")}">
		<div class="chips" id="groups" role="group" aria-label="{t("Show")}">{chips}</div>
		<label class="sort">{t("Sort by")} <select id="sort">{sorts}</select></label>
		<div class="chips" id="views" role="group" aria-label="{t("View")}"><button type="button" data-view="tiles" aria-pressed="true">{t("Tiles")}</button><button type="button" data-view="table" aria-pressed="false">{t("Table")}</button></div>
	</div>
	<div class="tiles" id="tiles">{"".join(self.tile(unit) for unit in units)}</div>
	<div class="scroll" id="table"><table><thead><tr>{head}</tr></thead><tbody>{"".join(self.unit_row(unit) for unit in units)}</tbody></table></div>
	<p id="nothing" class="dim" hidden>{t("No unit is called that.")}</p>
	<p class="dim note">{t("Commanders at level 1. Damage per second is for one target, and only if every shot hits.")}</p>
	<div class="tray" id="tray" hidden><div></div><button class="button" type="button" id="compare">{t("Compare")}</button></div>
	<dialog id="comparison" aria-label="{t("Compare")}"><form method="dialog"><button aria-label="{t("Close")}">×</button></form><h2>{t("Compare")}</h2><div class="scroll"></div></dialog>
</main>"""
        return self.page(t("All units and their numbers | Deus Ferrum"), t("Health, damage, range, speed and price of every unit, commander and building in Deus Ferrum."), "units.html", body, "units", ["catalog.js"])

    def marks(self, unit):
        """What the script of the database filters and sorts by."""
        return f'data-id="{unit["id"].lower()}" data-group="{group(unit)}" data-name="{escape(self.name(unit))}"'

    def picture(self, unit, up, loading="lazy"):
        return f'<img src="{up}{self.picture_of(unit)}" alt="" loading="{loading}" decoding="sync">'

    def tile(self, unit):
        values = self.measured(unit)
        few = [("health", "Health", ""), ("dps", "Per second", ""), ("range", "Range", "m")]
        numbers = "".join(f"<div><dt>{self.t(name)}</dt><dd>{self.shown(values[key], sign)}</dd></div>" for key, name, sign in few)
        kind = self.source(unit) if unit.get("saint") else self.t(unit["commander"]["title"] if unit["is_commander"] else GROUPS[group(unit)])
        return f"""<article class="tile" {self.marks(unit)}>
	<a href="{address(unit)}">{self.picture(unit, self.up("units.html"), "eager")}<p class="role">{escape(kind)}</p><h2>{escape(self.name(unit))}</h2></a>
	<dl>{numbers}</dl>
	<label><input type="checkbox" value="{unit['id'].lower()}"> {self.t("Compare")}</label>
</article>"""

    def unit_row(self, unit):
        values = self.measured(unit)
        cells = "".join(
            f'<td data-key="{key}" data-value="{-1 if values[key] is None else round(values[key], 3)}">{self.shown(values[key])}</td>' for key, _, _ in MEASURES
        )
        return f'<tr {self.marks(unit)}><th scope="row"><a href="{address(unit)}">{self.picture(unit, self.up("units.html"))}{escape(self.name(unit))}</a></th>{cells}</tr>'

    def source(self, unit):
        """Where a unit comes from."""
        return f"{unit['saint']}: {self.t(unit['specialization'])}" if unit.get("saint") else self.t(unit["source"])

    def unit_page(self, unit):
        t = self.t
        low = unit["id"].lower()
        path = f"units/{low}.html"
        up = self.up(path)
        name = escape(self.name(unit))
        order = list(GROUPS)
        others = sorted((one for one in self.units if not one["is_commander"]), key=lambda one: order.index(group(one)))
        place = others.index(unit)
        before, after = others[place - 1], others[(place + 1) % len(others)]
        values = self.measured(unit)
        large = "".join(
            f"<div><dt>{t(title)}</dt><dd>{self.shown(values[key], sign)}</dd></div>" for key, title, sign in MEASURES if values[key] is not None
        )
        body = f"""<main id="content" class="machine">
	<nav class="crumbs" aria-label="{t("You are here")}"><a href="../units.html">{t("All units")}</a><a href="../units.html?group={group(unit)}">{t(GROUPS[group(unit)])}</a><span aria-current="page">{name}</span></nav>
	<section class="first">
		<div>
			<p class="role">{escape(self.source(unit))}</p>
			<h1>{name}</h1>
			<p class="lead">{escape(t(unit['text']))}</p>
			<dl class="large">{large}</dl>
			<p><a class="button" href="../units.html?compare={low}">{t("Compare with others")}</a></p>
		</div>
		{self.figure(unit, up)}
	</section>
	{self.duels(unit, up)}
	<section class="pair">
		<div>
			<h2>{t("All numbers")}</h2>
			<dl class="numbers">{rows(self.unit_numbers(unit))}</dl>
		</div>
		{self.family(unit, up)}
	</section>
	<nav class="turn"><a href="{before['id'].lower()}.html">{escape(self.name(before))}</a><a href="../units.html">{t("All units")}</a><a href="{after['id'].lower()}.html">{escape(self.name(after))}</a></nav>
</main>"""
        title = t("{name}: all numbers | Deus Ferrum").format(name=self.name(unit))
        description = t("{text} Health, damage, range and speed of this unit in Deus Ferrum: {name}.").format(text=t(unit["text"]), name=self.name(unit))
        return self.page(title, description, path, body, "units", ["catalog.js"])

    def unit_numbers(self, unit):
        t, number = self.t, self.number
        weapon = unit["weapon"]
        pairs = [(t("Health"), number(unit["health"]))]
        if weapon:
            pairs += [
                (t("Damage"), number(weapon["damage"])),
                *([] if unit["id"] in BURSTS else [
                    (t("Time between shots"), f"{number(weapon['reload'])} s"),
                    (t("Damage per second"), number(damage_per_second(unit))),
                ]),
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
        squad = self.squads.get(unit["id"])
        if squad:
            pairs.append((t("Units in a squad"), number(squad["count"])))
            pairs.append((t("Metal for a squad, with each wave"), number(squad["metal"])))
            if squad["is_own"]:
                pairs.append((t("Squads for nothing, with each wave"), number(1)))
            elif squad["level"] > 1:
                pairs.append((t("Comes from level"), number(squad["level"])))
        if unit["metal"]:
            pairs.append((t("Worth in metal"), number(unit["metal"])))
            pairs.append((t("Metal in its wreck"), number(unit["wreck"])))
        return pairs

    def family(self, unit, up):
        """The saint to whom this unit belongs."""
        saint = "Brood" if unit["id"] == "Drone" else unit.get("saint")
        if not saint:
            return ""
        one = self.by_id[saint]
        link = f'<a href="../{address(one)}">{self.picture(one, up)}<span>{escape(one["name"])}</span></a>'
        return f'<div><h2>{self.t("Comes from")}</h2><div class="strip">{link}</div></div>'

    def duel(self, unit, target):
        """Shots and seconds until one unit has destroyed another, if every shot hits.
        `None` if it cannot."""
        weapon = unit["weapon"]
        # Bastions only shoot at what comes to them.
        is_out_of_reach = not unit["is_mobile"] and not target["is_mobile"]
        if not weapon or is_out_of_reach or (target["flies"] and not unit["hits_air"]):
            return None
        damage = weapon["damage"] * (weapon["against_light"] if target["is_light"] else 1.0)
        shots = math.ceil(target["health"] / damage)
        if shots > 1 and unit["id"] in BURSTS:
            return None
        return shots, (shots - 1) * weapon["reload"]

    def duels(self, unit, up):
        t = self.t
        lines = ""

        def side(result, is_faster):
            if result is None:
                return f'<td class="dim">{t("never")}</td>'
            shots, seconds = result
            return f'<td{" class=faster" if is_faster else ""}>{self.number(seconds)} s<small>{self.number(shots)} {t("shot" if shots == 1 else "shots")}</small></td>'

        for target in (self.by_id[name] for name in TARGETS):
            own, other = self.duel(unit, target), self.duel(target, unit)
            if not own and not other:
                continue
            is_first = bool(own) and (not other or own[1] < other[1])
            is_second = bool(other) and (not own or other[1] < own[1])
            lines += f'<tr><th scope="row"><a href="../{address(target)}">{self.picture(target, up)}{escape(self.name(target))}</a></th>{side(own, is_first)}{side(other, is_second)}</tr>'
        if not lines:
            return ""
        return f"""<section>
		<h2>{t("One against one")}</h2>
		<p>{t("The time until one unit destroys the other, if every shot hits. Range and speed do not count here. The faster side is bright.")}</p>
		<div class="scroll"><table class="duels"><thead><tr><th scope="col">{t("Enemy")}</th><th scope="col">{t("Is destroyed in")}</th><th scope="col">{t("Destroys this unit in")}</th></tr></thead><tbody>{lines}</tbody></table></div>
	</section>"""
