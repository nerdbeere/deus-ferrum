class_name Techs
## The specializations of the saints: their names, and the effects of the choices in their
## trees as text. What they do comes from the simulation, see `tree.rs`.

## In the order of `specializations` in `tree.rs`.
const NAMES := {
	GameSim.KILN: ["The Pyre", "The Foundry", "The Anvil"],
	GameSim.BARROW: ["The Feast", "The Graveyard", "The Crane"],
	GameSim.SHRIKE: ["The Ambush", "The Talons", "The Thornfield"],
	GameSim.PARAGON: ["The Choir", "The Order", "The Heavens"],
	GameSim.TEMPEST: ["The Conductor", "The Thundercloud", "The Squall"],
	GameSim.TOLL: ["The Cannonade", "The Breach", "The Vault"],
	GameSim.BROOD: ["The Nest", "The Web", "The Thirst"],
}
## What the own unit learns: its name and what it does.
const SKILLS := {
	GameSim.STOKER: ["Burning Ashes", "They leave burning ground where they burst"],
	GameSim.CRUCIBLE: ["Deep Pools", "Their burning ground is larger and lasts longer"],
	GameSim.SMITH: ["Heavy Hammers", "They stun twice as long"],
	GameSim.GHOUL: ["Hunger", "They eat twice as fast"],
	GameSim.GRAVEDIGGER: ["Mass Graves", "They raise two of the fallen at once"],
	GameSim.GRAPNEL: ["Iron Grip", "Whoever they pull is stunned"],
	GameSim.STALKER: ["Shadows", "They hide again after a moment"],
	GameSim.FALCON: ["Marked Prey", "Their victims take a third more damage from everyone"],
	GameSim.SOWER: ["Barbed Mines", "Their mines root"],
	GameSim.CHERUB: ["Three Hands", "They repair three units at once"],
	GameSim.TEMPLAR: ["Wide Shields", "They protect twice as far"],
	GameSim.SERAPH: ["Blinding Light", "Their bombs stun"],
	GameSim.COIL: ["Chain of Fire", "Their bolts jump to four enemies"],
	GameSim.THUNDERHEAD: ["Thunderclap", "Their lightning stuns for a moment"],
	GameSim.ZEPHYR: ["High Voltage", "They stun twice as long"],
	GameSim.BOMBARD: ["Shock Shells", "Their shells stun"],
	GameSim.SAPPER: ["Deep Armor", "Bastions do almost nothing to them"],
	GameSim.RAMPART: ["Great Dome", "Their dome is half again as large"],
	GameSim.HATCHERY: ["Hurried Birth", "They build almost twice as fast"],
	GameSim.WEAVER: ["Strong Silk", "They hold their victims twice as long"],
	GameSim.LEECH: ["Shared Blood", "They feed everyone around them twice as well"],
}
## One name for each effect, in the order of `Boon` in `tree.rs`. The last one is for more units.
const BOONS: Array[String] = [
	"Stronger Arms", "Thick Plates", "Oath of the Line", "Siege Plates", "Wall Breakers", "Giant Slayers", "Forced March",
	"Long Guns", "Self-Repair", "Live Coals", "Graveborn", "Grave Tax", "Live Wire", "First Blood", "Shock Rounds",
	"Nest Hulls", "Easy Prey", "Follow the Saint", "", "Big Game", "Reinforcements",
]
const EMBER := 9
const SLOW := 14
const SKILL := 18
const POACH := 19
const EXTRA := 20


static func _choice(saint: int, specialization: int, fork: int, option: int) -> Dictionary:
	return GameSim.specializations(saint)[specialization].forks[fork][option]


static func unit_of(saint: int, specialization: int) -> int:
	return GameSim.specializations(saint)[specialization].unit


static func unit_name(kind: int) -> String:
	return Engine.get_main_loop().root.tr(Hud.TIPS[kind]).get_slice("\n", 0)


static func title_of(saint: int, specialization: int, fork: int, option: int) -> String:
	var effect: Dictionary = _choice(saint, specialization, fork, option).effects[0]
	var root: Node = Engine.get_main_loop().root
	if effect.boon == SKILL:
		return root.tr(SKILLS[unit_of(saint, specialization)][0])
	return root.tr(BOONS[EXTRA if effect.kind >= 0 else effect.boon])


## For whom it is, and one line for each effect, in the language of the player.
static func text_of(saint: int, specialization: int, fork: int, option: int) -> String:
	var root: Node = Engine.get_main_loop().root
	var choice := _choice(saint, specialization, fork, option)
	var unit := unit_of(saint, specialization)
	var lines := PackedStringArray()
	if choice.is_own:
		lines.append(root.tr("Only %s") % unit_name(unit))
	else:
		lines.append(root.tr("All waves of your team"))
	for effect: Dictionary in choice.effects:
		if effect.boon == SKILL:
			lines.append(root.tr(SKILLS[unit][1]))
		elif effect.kind >= 0 and choice.is_own:
			lines.append(root.tr("A larger squad in each wave"))
		else:
			lines.append(_line(effect))
	return "\n".join(lines)


## The unit that a choice is about, or -1.
static func picture_of(saint: int, specialization: int, fork: int, option: int) -> int:
	var choice := _choice(saint, specialization, fork, option)
	if choice.is_own:
		return unit_of(saint, specialization)
	for effect: Dictionary in choice.effects:
		if effect.kind >= 0:
			return effect.kind
	return -1


static func _line(effect: Dictionary) -> String:
	var root: Node = Engine.get_main_loop().root
	# In the order of `Boon` in `tree.rs`.
	var boons: Array[String] = [
		root.tr("%s%% more damage"),
		root.tr("%s%% less damage taken"),
		root.tr("%s%% less damage from commanders"),
		root.tr("%s%% less damage from bastions"),
		root.tr("%s%% more damage to buildings"),
		root.tr("%s%% more damage to commanders and giants"),
		root.tr("%s%% faster"),
		root.tr("%s%% more range"),
		root.tr("Out of a fight: %s%% health per second"),
		root.tr("They burst when they fall: %s damage"),
		root.tr("%s%% of them rise again"),
		root.tr("Your team gets %s%% of each victim's price"),
		root.tr("%s%% of their hits jump to two more enemies"),
		root.tr("%s%% more damage with the first shot"),
		root.tr("They slow down their victims for %s s"),
		root.tr("Two bots come out of %s%% of the fallen"),
		root.tr("%s%% more damage to enemies who are\nslow, rooted, stunned or marked"),
		root.tr("%s%% more damage close to a commander"),
		"",
		root.tr("They also pull commanders"),
	]
	var units := {
		GameSim.BOT: root.tr("+%s bots in each wave, for nothing"),
		GameSim.ARTILLERY: root.tr("+%s artillery in each wave, for nothing"),
		GameSim.TANK: root.tr("+%s tanks in each wave, for nothing"),
	}
	if effect.kind >= 0:
		if effect.amount < 1.0:
			var rhythm := roundi(1.0 / effect.amount)
			return (root.tr("A Warden with one of %d waves, for nothing") if effect.kind == GameSim.WARDEN else root.tr("A Colossus with one of %d waves, for nothing")) % rhythm
		return units[effect.kind] % str(roundi(effect.amount))
	var text := boons[effect.boon]
	match int(effect.boon):
		EMBER:
			return text % str(roundi(effect.amount))
		SLOW:
			return text % Language.decimal(effect.amount)
		POACH:
			return text
	return text % str(roundi(effect.amount * 100.0))
