class_name Commanders
## Everything the interface shows about each commander. A new one only needs an entry here.

const MOSS := Color(0.70, 0.82, 0.30)
const BLOOD := Color(0.86, 0.33, 0.36)
const GOLD := Color(0.95, 0.80, 0.42)
const STORM := Color(0.72, 0.58, 1.0)
const VERDIGRIS := Color(0.38, 0.80, 0.64)
const AMBER := Color(0.93, 0.66, 0.18)

const LIST := {
	GameSim.KILN: {
		"name": "Kiln",
		"role": "Fighter",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 4, "Toughness": 4, "Against waves": 5, "For the team": 3, "Speed": 2 },
		"difficulty": 1,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [],
		"clears": [0, 1],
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
				"symbol": SkillButton.Symbol.BREATH,
				"tip": "Furnace Breath\nFor 3 seconds, Kiln breathes fire at everyone ahead of it while it\nwalks. The fire slows enemies and shields Kiln.",
				"accent": Color(1.0, 0.52, 0.14),
			},
			{
				"symbol": SkillButton.Symbol.HAMMER,
				"tip": "Hammer\nSlams the ground in front of Kiln and stuns everyone there.\nThe hotter Kiln is, the larger the slam and the longer the stun.",
				"accent": Color(1.0, 0.52, 0.14),
			},
			{
				"symbol": SkillButton.Symbol.ERUPTION,
				"tip": "Eruption (ultimate)\nAfter a short warning the ground erupts, throws everyone into the\nair and leaves a lake of lava.",
				"accent": Color(1.0, 0.30, 0.16),
			},
		],
	},
	GameSim.BARROW: {
		"name": "Barrow",
		"role": "Catcher",
		## From 1 to 5, for the selection.
		"strengths": { "Attack": 3, "Toughness": 5, "Against waves": 3, "For the team": 3, "Speed": 4 },
		"difficulty": 2,
		## Abilities that strengthen allies, and that clear waves.
		"helps": [],
		"clears": [],
		"title": "Barrow, the Wreck Eater",
		"summary": "Catches enemies and throws them around. Lives off wrecks.",
		"charge_colors": [Color(0.25, 0.29, 0.13), MOSS],
		## Copy of `brand/crests/barrow.svg`.
		"crest": preload("res://game/ui/crest_barrow.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.HOPPER,
			"tip": "Hopper (passive)\nReclaimed wrecks fill Barrow's hopper. The fuller it is, the less\ndamage Barrow takes and the harder its attacks hit. Eating also repairs it.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.HOOK,
				"tip": "Hook\nA claw on a chain. Pulls the first enemy it meets to Barrow,\nexcept giants and buildings.",
				"accent": MOSS,
			},
			{
				"symbol": SkillButton.Symbol.SCRAP_WALL,
				"tip": "Scrap Wall\nHeaps up a wall that stops enemies, and every shot hits it. Your team\nwalks through it. It costs eaten scrap: the more, the longer it stands.",
				"accent": MOSS,
			},
			{
				"symbol": SkillButton.Symbol.MAW,
				"tip": "Maw\nGrabs an enemy right next to Barrow and throws it far over its\nback, stunned. Not giants.",
				"accent": MOSS,
			},
			{
				"symbol": SkillButton.Symbol.AVALANCHE,
				"tip": "Avalanche (ultimate)\nHurls the whole load and throws everyone out of the circle.\nA full hopper does more than three times the damage.",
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
		"helps": [],
		"clears": [0, 2],
		"title": "Shrike, the Impaler",
		"summary": "Hides, sets traps and strikes once. Deadly to commanders, but fragile.",
		"charge_colors": [Color(0.35, 0.12, 0.15), BLOOD],
		## Copy of `brand/crests/shrike.svg`.
		"crest": preload("res://game/ui/crest_shrike.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.PATIENCE,
			"tip": "Patience (passive)\nThe longer Shrike holds back, the harder its next attack or lance\nhits, up to three times as hard, and the faster it recovers.\nAfter 4 calm seconds nobody sees it until it strikes.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.LANCE,
				"tip": "Lance\nShrike stands still and aims for half a second. Then a wide lance goes\nthrough a whole wave. Hurts giants and commanders most.",
				"accent": BLOOD,
			},
			{
				"symbol": SkillButton.Symbol.TRAP,
				"tip": "Thorn Trap\nA trap that everyone can see. The first commander or giant who steps\non it is rooted. Up to three of them wait at the same time.",
				"accent": BLOOD,
			},
			{
				"symbol": SkillButton.Symbol.POUNCE,
				"tip": "Pounce\nLeaps to a place, also over cliffs, and hurts everyone where it\nlands. Ready again at once after it kills a commander or a giant.",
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
		"helps": [0, 1, 2],
		"clears": [],
		"title": "Paragon, the Standard Bearer",
		"summary": "Commands the wave: whom it attacks, what it survives, and who comes back.",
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
				"tip": "Decree\nNames one enemy, or a bastion. All units of your waves near it\nattack it, and it takes a third more damage for 5 seconds.",
				"accent": GOLD,
			},
			{
				"symbol": SkillButton.Symbol.LIGHT_WALL,
				"tip": "Wall of Light\nRaises a wall that stops every enemy shot, also those of\ncommanders and bastions. Everybody can walk through it.",
				"accent": GOLD,
			},
			{
				"symbol": SkillButton.Symbol.BANNER,
				"tip": "Banner\nPlants a banner for 10 seconds: allies around it fight and move\nfaster. Use it again, and Paragon is back at the banner at once\nand stuns everyone there.",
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
		"helps": [],
		"clears": [0],
		"title": "Tempest, the Caged Storm",
		"summary": "Ties enemies down and bursts lightning among them. Never stands still.",
		"charge_colors": [Color(0.23, 0.17, 0.42), STORM],
		## Copy of `brand/crests/tempest.svg`.
		"crest": preload("res://game/ui/crest_tempest.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.CURRENT,
			"tip": "Current (passive)\nMoving charges Tempest. The fuller its charge, the more enemies\nits next attack jumps to, up to seven. A lone enemy gets it all.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.BALL_LIGHTNING,
				"tip": "Ball Lightning\nThrows a ball that stays for 3 seconds and shocks everyone\naround it. Use it again, and it bursts and stuns them.",
				"accent": STORM,
			},
			{
				"symbol": SkillButton.Symbol.CHAIN,
				"tip": "Chain\nTies lightning to an enemy. It hurts and slows. If the enemy does\nnot get away in time, it is rooted.",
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
		"helps": [],
		"clears": [0],
		"title": "Toll, the Siege Bell",
		## What its bar shows, if not the passive ability.
		"charge": "Siege mode",
		"summary": "In siege mode, it outranges everything. Slow, and helpless on the move.",
		"charge_colors": [Color(0.13, 0.28, 0.24), VERDIGRIS],
		## Copy of `brand/crests/toll.svg`.
		"crest": preload("res://game/ui/crest_toll.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.FOOTING,
			"tip": "Siege Gun (passive)\nIts attacks burst, and do two and a half times the damage to buildings.\n40% of the metal of distant victims flies to Toll at once.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.KNELL,
				"tip": "Knell\nA heavy shell with a long way to fall. Hits harder in siege mode.",
				"accent": VERDIGRIS,
			},
			{
				"symbol": SkillButton.Symbol.PEAL,
				"tip": "Peal\nRings its bell twice. The first ring throws everyone back. The\nsecond one reaches further and stuns.",
				"accent": VERDIGRIS,
			},
			{
				"symbol": SkillButton.Symbol.SIEGE,
				"tip": "Siege\nStarts or ends the siege mode. Toll cannot move then, but it attacks on its own,\nreaches almost twice as far, hits harder and takes less damage.\nThe spades throw back enemies who are close.",
				"accent": VERDIGRIS,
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
		"helps": [],
		"clears": [0, 2],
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
				"symbol": SkillButton.Symbol.WEB,
				"tip": "Web\nSpins a web that slows enemies. After a moment it closes and roots\neveryone who is still in it.",
				"accent": AMBER,
			},
			{
				"symbol": SkillButton.Symbol.INFEST,
				"tip": "Infest\nPoisons up to six enemies. They lose health for 8 seconds.\nIf a poisoned enemy falls, it bursts and one of your drones comes out.",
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


## The light of its ember, for the interface.
static func color(kind: int) -> Color:
	return LIST[kind].abilities[0].accent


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
