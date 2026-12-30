class_name Commanders
## Everything the interface shows about each commander. A new one only needs an entry here.

const BONE := Color(0.88, 0.72, 0.46)
const BLOOD := Color(0.86, 0.33, 0.36)

const LIST := {
	GameSim.KILN: {
		"name": "Kiln",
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
				"sound": "slag",
			},
			{
				"symbol": SkillButton.Symbol.STOKE,
				"tip": "Stoke\nShields Kiln. Allies around it move and fire faster for 5 seconds.",
				"accent": Color(1.0, 0.52, 0.14),
				## Heard by everyone nearby, so it comes from the server.
				"sound": "",
			},
			{
				"symbol": SkillButton.Symbol.DASH,
				"tip": "Piston Dash\nCharges forward and throws enemies out of the way.",
				"accent": Color(1.0, 0.52, 0.14),
				"sound": "dash",
			},
			{
				"symbol": SkillButton.Symbol.ERUPTION,
				"tip": "Eruption (ultimate)\nAfter a short warning the ground erupts and leaves a lake of lava.",
				"accent": Color(1.0, 0.30, 0.16),
				"sound": "",
			},
		],
	},
	GameSim.BARROW: {
		"name": "Barrow",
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
				"sound": "dash",
			},
			{
				"symbol": SkillButton.Symbol.DEVOUR,
				"tip": "Devour\nSwallows all wrecks around Barrow at once and repairs it,\nmore so the more there is to eat.",
				"accent": BONE,
				"sound": "crash",
			},
			{
				"symbol": SkillButton.Symbol.STAMPEDE,
				"tip": "Stampede\nRuns much faster for 3 seconds and tramples enemies nearby.",
				"accent": BONE,
				"sound": "dash",
			},
			{
				"symbol": SkillButton.Symbol.AVALANCHE,
				"tip": "Avalanche (ultimate)\nHurls the whole load. An empty hopper does little damage,\na full one more than four times as much.",
				"accent": Color(1.0, 0.30, 0.16),
				"sound": "",
			},
		],
	},
	GameSim.SHRIKE: {
		"name": "Shrike",
		"title": "Shrike, the Impaler",
		"summary": "Strikes from hiding. Deadly to giants and commanders, but fragile.",
		"charge_colors": [Color(0.35, 0.12, 0.15), BLOOD],
		## Copy of `brand/crests/shrike.svg`.
		"crest": preload("res://game/ui/crest_shrike.svg"),
		"passive": {
			"symbol": SkillButton.Symbol.PATIENCE,
			"tip": "Patience (passive)\nThe longer Shrike holds back, the harder its next attack or lance\nhits, up to three times as hard. Grows faster while cloaked.",
		},
		"abilities": [
			{
				"symbol": SkillButton.Symbol.LANCE,
				"tip": "Lance\nGoes through everything in a line.\nHurts giants and commanders most.",
				"accent": BLOOD,
				"sound": "lance",
			},
			{
				"symbol": SkillButton.Symbol.CLOAK,
				"tip": "Cloak\nFaster, and hidden from sight and radar for 6 seconds. Ends when\nShrike attacks, uses an ability or gets hurt. Enemies very close\nsee it anyway. Cloaked, it only attacks when told to.",
				"accent": BLOOD,
				"sound": "cloak",
			},
			{
				"symbol": SkillButton.Symbol.POUNCE,
				"tip": "Pounce\nLeaps to a place, also over cliffs, and hurts enemies where it\nlands. Half of its patience comes back.",
				"accent": BLOOD,
				"sound": "dash",
			},
			{
				"symbol": SkillButton.Symbol.VERDICT,
				"tip": "Verdict (ultimate)\nMarks the greatest enemy in the circle and executes it a moment\nlater. The more health it has lost, the more this hurts.\nCover saves the victim.",
				"accent": Color(1.0, 0.30, 0.16),
				"sound": "",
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
