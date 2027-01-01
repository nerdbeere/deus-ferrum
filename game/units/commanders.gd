class_name Commanders
## Everything the interface shows about each commander. A new one only needs an entry here.

const BONE := Color(0.88, 0.72, 0.46)
const BLOOD := Color(0.86, 0.33, 0.36)
const GOLD := Color(0.95, 0.80, 0.42)
const STORM := Color(0.45, 0.68, 1.0)
const STEEL := Color(0.68, 0.74, 0.80)
const AMBER := Color(0.93, 0.66, 0.18)

const LIST := {
	GameSim.KILN: {
		"name": "Kiln",
		"role": "Fighter",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 4, "Toughness": 4, "Against waves": 5, "For the team": 3, "Speed": 2 },
		"difficulty": 1,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [1],
		"clears": [0],
		"title": "Kiln, the Walking Foundry",
		"summary": "Runs hot. The longer it fights, the closer it gets to its meltdown.",
		"charge_colors": [Color(0.75, 0.22, 0.06), Color(1.0, 0.72, 0.25)],
		## Copy of `brand/crests/kiln.svg`.
		"crest": preload("res://game/ui/crest_kiln.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.HEAT,
			"tip": "Heat (passive)\nAttacks and abilities heat Kiln up. At full heat it melts down:\nfor 6 seconds its attacks are twice as fast and explode.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.SLAG,
				"tip": "Slag Shot\nMolten shot along a line. Goes through light units, bursts on\nheavy ones and leaves burning ground.",
				"accent": Color(1.0, 0.52, 0.14),
			},
			{
				"symbol": SkillButton.Symbol.STOKE,
				"tip": "Stoke\nShields Kiln. Allies around it move and fire faster for 5 seconds.",
				"accent": Color(1.0, 0.52, 0.14),
				## Heard by everyone nearby, so it comes from the server.
			},
			{
				"symbol": SkillButton.Symbol.DASH,
				"tip": "Piston Dash\nCharges forward and throws enemies out of the way.",
				"accent": Color(1.0, 0.52, 0.14),
			},
			{
				"symbol": SkillButton.Symbol.ERUPTION,
				"tip": "Eruption (ultimate)\nAfter a short warning the ground erupts and leaves a lake of lava.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
	GameSim.BARROW: {
		"name": "Barrow",
		"role": "Brawler",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 3, "Toughness": 5, "Against waves": 3, "For the team": 3, "Speed": 4 },
		"difficulty": 2,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [1],
		"clears": [2],
		"title": "Barrow, the Wreck Eater",
		"summary": "Lives off wrecks. Weak when empty, hard to stop when full.",
		"charge_colors": [Color(0.42, 0.36, 0.30), BONE],
		## Copy of `brand/crests/barrow.svg`.
		"crest": preload("res://game/ui/crest_barrow.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.HOPPER,
			"tip": "Hopper (passive)\nReclaimed wrecks fill Barrow's hopper. The fuller it is, the less\ndamage Barrow takes and the harder its attacks hit.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.HOOK,
				"tip": "Hook\nA claw on a chain. Pulls the first enemy it meets to Barrow,\nexcept giants and buildings.",
				"accent": BONE,
			},
			{
				"symbol": SkillButton.Symbol.DEVOUR,
				"tip": "Devour\nSwallows up to 50 metal from the wrecks around Barrow at once and\nrepairs it. Allies nearby get plates from the scrap: a third less\ndamage for 5 seconds.",
				"accent": BONE,
			},
			{
				"symbol": SkillButton.Symbol.STAMPEDE,
				"tip": "Stampede\nRuns much faster for 3 seconds and tramples everyone in its way,\nright through a wave.",
				"accent": BONE,
			},
			{
				"symbol": SkillButton.Symbol.AVALANCHE,
				"tip": "Avalanche (ultimate)\nHurls the whole load. An empty hopper does little damage,\na full one more than four times as much.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
	GameSim.SHRIKE: {
		"name": "Shrike",
		"role": "Hunter",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 5, "Toughness": 2, "Against waves": 3, "For the team": 3, "Speed": 5 },
		"difficulty": 3,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [1],
		"clears": [0, 2],
		"title": "Shrike, the Impaler",
		"summary": "Strikes from hiding. Deadly to giants and commanders, but fragile.",
		"charge_colors": [Color(0.35, 0.12, 0.15), BLOOD],
		## Copy of `brand/crests/shrike.svg`.
		"crest": preload("res://game/ui/crest_shrike.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.PATIENCE,
			"tip": "Patience (passive)\nThe longer Shrike holds back, the harder its next attack or lance\nhits, up to three times as hard, and the faster it recovers.\nGrows faster while cloaked.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.LANCE,
				"tip": "Lance\nShrike stands still and aims for half a second. Then a wide lance goes\nthrough a whole wave. Hurts giants and commanders most.",
				"accent": BLOOD,
			},
			{
				"symbol": SkillButton.Symbol.CLOAK,
				"tip": "Call of the Hunt\nAllies nearby charge: faster, and quicker with their weapons.\nShrike itself vanishes for 6 seconds, until it attacks, uses an\nability or gets hurt. Enemies very close see it anyway.",
				"accent": BLOOD,
			},
			{
				"symbol": SkillButton.Symbol.POUNCE,
				"tip": "Pounce\nLeaps to a place, also over cliffs, and crushes a group of units\nwhere it lands. Half of its patience comes back.",
				"accent": BLOOD,
			},
			{
				"symbol": SkillButton.Symbol.VERDICT,
				"tip": "Verdict (ultimate)\nMarks the commander or giant you point at, and executes it after\n1.6 seconds. The more health it has lost, the more this hurts.\nCover and distance save the victim, and everyone sees the line.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
	GameSim.PARAGON: {
		"name": "Paragon",
		"role": "Guardian",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 3, "Toughness": 3, "Against waves": 3, "For the team": 5, "Speed": 3 },
		"difficulty": 1,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [1, 2],
		"clears": [0],
		"title": "Paragon, the Standard Bearer",
		"summary": "As strong as the army around it. Protects it, and brings back the fallen.",
		"charge_colors": [Color(0.40, 0.34, 0.22), GOLD],
		## Copy of `brand/crests/paragon.svg`.
		"crest": preload("res://game/ui/crest_paragon.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.DEVOTION,
			"tip": "Devotion (passive)\nThe more allied units follow Paragon, the harder it hits and the\nless damage it takes. All allies around it take less damage.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.DECREE,
				"tip": "Decree\nGoes through everyone in a line. Enemies it hits take a third\nmore damage from everything for 5 seconds.",
				"accent": GOLD,
			},
			{
				"symbol": SkillButton.Symbol.SHIELD_WALL,
				"tip": "Shield Wall\nAllies around Paragon take less than half the damage\nfor 4 seconds.",
				"accent": GOLD,
			},
			{
				"symbol": SkillButton.Symbol.ADVANCE,
				"tip": "Advance\nCharges ahead. Allies around it run much faster for a moment.",
				"accent": GOLD,
			},
			{
				"symbol": SkillButton.Symbol.MIRACLE,
				"tip": "Miracle (ultimate)\nUnits of your team that fell here in the last 25 seconds come\nback. Their wrecks are used up.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
	GameSim.TEMPEST: {
		"name": "Tempest",
		"role": "Skirmisher",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 4, "Toughness": 3, "Against waves": 4, "For the team": 3, "Speed": 5 },
		"difficulty": 3,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [1],
		"clears": [0, 1],
		"title": "Tempest, the Caged Storm",
		"summary": "Throws lightning into crowds. Has to keep moving to stay charged.",
		"charge_colors": [Color(0.16, 0.22, 0.42), STORM],
		## Copy of `brand/crests/tempest.svg`.
		"crest": preload("res://game/ui/crest_tempest.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.CURRENT,
			"tip": "Current (passive)\nMoving charges Tempest. The fuller its charge, the more enemies\nits next attack jumps to, up to seven. A lone enemy gets it all.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.BALL_LIGHTNING,
				"tip": "Ball Lightning\nThrows a ball of lightning. It stays where it lands for 3 seconds\nand shocks all enemies around it.",
				"accent": STORM,
			},
			{
				"symbol": SkillButton.Symbol.STATIC_FIELD,
				"tip": "Static Field\nCharges allies nearby: they move and fire faster for 4 seconds.\nShields Tempest, hurts enemies around it and slows them.",
				"accent": STORM,
			},
			{
				"symbol": SkillButton.Symbol.FLICKER,
				"tip": "Flicker\nIs somewhere else at once, also across cliffs. Leaves a discharge\nbehind and gains half a charge.",
				"accent": STORM,
			},
			{
				"symbol": SkillButton.Symbol.STORM,
				"tip": "Storm (ultimate)\nFor 6 seconds, lightning strikes again and again within an area\nand slows everyone in it. Nobody is struck more than once per\nsecond, so it is worth most against a crowd.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
	GameSim.TOLL: {
		"name": "Toll",
		"role": "Siege",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 4, "Toughness": 2, "Against waves": 5, "For the team": 3, "Speed": 1 },
		"difficulty": 2,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [1],
		"clears": [0],
		"title": "Toll, the Siege Bell",
		## What its bar shows, if not the passive ability.
		"charge": "Siege mode",
		"summary": "In siege mode, it outranges everything. Slow, and helpless on the move.",
		"charge_colors": [Color(0.26, 0.29, 0.32), STEEL],
		## Copy of `brand/crests/toll.svg`.
		"crest": preload("res://game/ui/crest_toll.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.FOOTING,
			"tip": "Siege Gun (passive)\nIts attacks burst, and do two and a half times the damage to buildings.\nHalf of the metal of distant victims flies to Toll at once.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.KNELL,
				"tip": "Knell\nA heavy shell with a long way to fall. Hits harder in siege mode.",
				"accent": STEEL,
			},
			{
				"symbol": SkillButton.Symbol.PEAL,
				"tip": "Peal\nRings its bell: throws enemies back and slows them. Allies who\nhear it stand firm: a third less damage for 5 seconds.",
				"accent": STEEL,
			},
			{
				"symbol": SkillButton.Symbol.SIEGE,
				"tip": "Siege\nStarts or ends the siege mode. Toll cannot move then, but it attacks on its own,\nreaches almost twice as far, hits harder and takes less damage.\nThe spades throw back enemies who are close.",
				"accent": STEEL,
			},
			{
				"symbol": SkillButton.Symbol.LAST_HOUR,
				"tip": "Last Hour (ultimate)\nShells rain on an area for 5 seconds, from very far away.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
	GameSim.BROOD: {
		"name": "Brood",
		"role": "Summoner",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 3, "Toughness": 3, "Against waves": 3, "For the team": 4, "Speed": 3 },
		"difficulty": 2,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [1],
		"clears": [0],
		"title": "Brood, the Machine Mother",
		"summary": "Never fights alone. Builds drones and sends them ahead.",
		"charge_colors": [Color(0.36, 0.27, 0.10), AMBER],
		## Copy of `brand/crests/brood.svg`.
		"crest": preload("res://game/ui/crest_brood.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.DRONES,
			"tip": "Drones (passive)\nBrood builds a drone every few seconds, up to eight. They follow it,\nrepair it and die with it.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.SWARM,
				"tip": "Swarm\nSends all drones to a place. They dive on everyone there first,\nand return after a while.",
				"accent": AMBER,
			},
			{
				"symbol": SkillButton.Symbol.CLUTCH,
				"tip": "Clutch\nFive more drones at once, up to fourteen in all.\nAllies nearby are repaired for 5 seconds.",
				"accent": AMBER,
			},
			{
				"symbol": SkillButton.Symbol.SKITTER,
				"tip": "Skitter\nJumps to a place, also over cliffs, and calls its drones along.",
				"accent": AMBER,
			},
			{
				"symbol": SkillButton.Symbol.HIVE,
				"tip": "Hive (ultimate)\nFor 9 seconds a hive makes one drone after the other,\nbeyond the usual limit. Those too many soon fall apart.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
}


static func of(kind: int) -> Dictionary:
	return LIST[kind]


static func find(name: String) -> int:
	for kind: int in LIST:
		if LIST[kind].name == name:
			return kind
	return GameSim.KILN


## The one the player used last.
static func preferred() -> int:
	return find(Settings.read("player/commander"))


static func prefer(kind: int) -> void:
	Settings.write("player/commander", LIST[kind].name)


## Its crest, for the interface.
static func picture(kind: int, width: float) -> TextureRect:
	var crest := TextureRect.new()
	crest.texture = of(kind).crest
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.custom_minimum_size = Vector2(width, width * 1.25)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return crest
