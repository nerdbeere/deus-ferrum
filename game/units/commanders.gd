class_name Commanders
## Everything the interface shows about each commander. A new one only needs an entry here.

const LIST := {
	GameSim.COMMANDER: {
		"name": "Kiln",
		"title": "Kiln, the Walking Foundry",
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
}


static func of(kind: int) -> Dictionary:
	return LIST[kind]
