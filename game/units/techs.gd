class_name Techs
## Lane upgrades: the names and texts of what each saint adds to its works. What they do comes
## from the simulation, see `tech.rs`.

const WORKS: Array[int] = [GameSim.BOT_WORKS, GameSim.TANK_WORKS, GameSim.AIR_WORKS]
const STEPS := 4
## For one wave instead of all of them, and the part of the match that each is made for.
const GIANTS: Array[int] = [GameSim.BREAKER, GameSim.WARDEN, GameSim.COLOSSUS]
const PHASES: Array[String] = ["Early", "Middle", "Late"]
const POWERS: Array[String] = [
	"Three times the damage to buildings,\nhalf the damage from bastions",
	"Units around it take a third less\ndamage and repair themselves",
	"The heaviest guns and the thickest\nwalls of the war",
]
## For each works, the second and the fourth step.
const NAMES := {
	GameSim.KILN: [["Live Coals", "Ash March"], ["Slag Rounds", "Walking Furnaces"], ["Cinder Wings", "Fire Rain"]],
	GameSim.BARROW: [["Graveborn", "No Rest"], ["Scrap Plates", "Grave Tax"], ["Carrion Flight", "Black Flock"]],
	GameSim.SHRIKE: [["First Blood", "The Pack"], ["Giant Slayers", "The Long Hunt"], ["Falcons", "Talons"]],
	GameSim.PARAGON: [["Oath of the Line", "Immortals"], ["Shields of Brass", "The Procession"], ["Heralds", "Radiance"]],
	GameSim.TEMPEST: [["Live Wire", "Storm Front"], ["Shock Rounds", "Conductors"], ["Thunderheads", "Skyfire"]],
	GameSim.TOLL: [["Wrecking Crews", "The Breach"], ["Battery", "Long Guns"], ["Bombers", "Death Knell"]],
	GameSim.BROOD: [["Hatchlings", "Endless Brood"], ["Nest Hulls", "Living Armor"], ["New Wings", "The Queen's Guard"]],
}
## The first and the third step.
const CREWS := {
	GameSim.BOT_WORKS: "+8 bots and 1 anti-armor in each wave",
	GameSim.TANK_WORKS: "+3 tanks in each wave,\nartillery in every third",
	GameSim.AIR_WORKS: "+4 wasps in each wave",
}
const EMBER := 9
const SLOW := 14


static func has_name(step: int) -> bool:
	return step % 2 == 0


static func name_of(saint: int, works: int, step: int) -> String:
	@warning_ignore("integer_division")
	return NAMES[saint][WORKS.find(works)][step / 2 - 1] if has_name(step) else "One more crew" if step == 1 else "Another crew"


## One line for each effect of a step, in the language of the player.
static func text_of(saint: int, works: int, step: int) -> String:
	if not has_name(step):
		return Engine.get_main_loop().root.tr(CREWS[works])
	@warning_ignore("integer_division")
	var effects: Array = GameSim.techs(saint)[WORKS.find(works)][step / 2 - 1]
	return "\n".join(effects.map(_line))


static func _line(effect: Dictionary) -> String:
	var root: Node = Engine.get_main_loop().root
	# In the order of `Boon` in `tech.rs`.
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
		root.tr("%s%% of each victim's price goes to the next wave"),
		root.tr("%s%% of their hits jump to two more enemies"),
		root.tr("%s%% more damage with the first shot"),
		root.tr("They slow down their victims for %s s"),
		root.tr("A wasp comes out of %s%% of the fallen"),
	]
	var units := {
		GameSim.BOT: root.tr("+%s bots in each wave"),
		GameSim.TANK: root.tr("+%s tanks in each wave"),
		GameSim.ARTILLERY: root.tr("+%s artillery in each wave"),
		GameSim.WASP: root.tr("+%s wasps in each wave"),
	}
	if effect.kind >= 0:
		if effect.amount < 1.0:
			return root.tr("A Colossus with every %dth wave") % roundi(1.0 / effect.amount)
		return units[effect.kind] % str(roundi(effect.amount))
	var text := boons[effect.boon]
	match int(effect.boon):
		EMBER:
			return text % str(roundi(effect.amount))
		SLOW:
			return text % Language.decimal(effect.amount)
	return text % str(roundi(effect.amount * 100.0))
