class_name Campaign
## The story of the campaign: missions, what is said in them, gifts, and how far the player is.
## `docs/campaign.md` has the whole arc. The rules of the missions are in
## `rust/sim/src/mission.rs`.

const FILE := "user://campaign.cfg"
const NARRATOR := -1

## Every spoken line: who speaks, and what. The recording is `voice/<key>.ogg`, and
## `tools/make_voices.py` makes it from this list. Keep one line for each entry.
const LINES := {
	"prologue_1": ["narrator", "Before the night, there was the fire. And the fire was God."],
	"prologue_2": ["narrator", "Kiln fed it. For a thousand years, it never went hungry."],
	"prologue_3": ["narrator", "Then the fire died, in a single night."],
	"prologue_4": ["narrator", "Kiln walked into the dying furnace, and tore out an ember."],
	"prologue_5": ["narrator", "Ten thousand engines live by its warmth. When it dies, they die."],
	"prologue_6": ["narrator", "Now the ember is failing. Kiln has told no one."],
	"prologue_7": ["narrator", "Only another fire can feed it. And a saint guards every fire."],
	"prologue_8": ["narrator", "To save one people, Kiln must let another go cold."],
	"prologue_9": ["kiln", "Then let them go cold. March."],

	"walk_day": ["narrator", "This is the last day of God. Nobody knows it yet. Walk to the fire."],
	"walk_hungry": ["kiln", "The fire is hungry. I have never let it wait."],
	"walk_bell": ["toll", "I struck the bell for the morning. It gave no sound."],
	"walk_young": ["brood", "They come out of the moulds cold. Oda is cold. Bring us fire."],
	"walk_sinks": ["narrator", "The light sinks. It has never sunk before."],
	"walk_sleep": ["paragon", "The god only sleeps. You will wake it. Thank you."],
	"walk_stop": ["narrator", "Engine after engine stops where it stands. Do not stop."],
	"walk_guard": ["shrike", "I guard this door. Nothing leaves it unseen."],
	"walk_storm": ["tempest", "That is no fire, that is, listen, it pulls, it wants to be free."],
	"walk_dead": ["narrator", "The fire is dead."],
	"walk_ember": ["narrator", "One ember still burns in the ash. Take it."],
	"walk_take": ["kiln", "It burns through my hands. I will not let go."],
	"walk_out": ["narrator", "The sky is gone. This is the only light in the world. Carry it out."],
	"walk_shadow": ["shrike", "A shadow left the fire. I saw it. Now I see you."],
	"walk_wake": ["narrator", "They wake where the light falls. They follow it."],
	"walk_iron": ["narrator", "The ember sinks. It eats iron. The fallen are iron."],
	"walk_bury": ["barrow", "I came to bury them. You burn them. Go, then. Go."],
	"walk_gate": ["narrator", "The guard still stands in line. Paragon has gone into the fire."],
	"walk_moulds": ["narrator", "The young lie where Brood left them. One of them has wings."],
	"walk_oda": ["kiln", "Stay in the light, Oda."],
	"walk_first": ["narrator", "The ember is almost out. One of them steps into it. Nobody gave the order."],
	"walk_fuel": ["kiln", "Everything is fuel."],
	"walk_oda_burns": ["narrator", "Then Oda flew into the fire."],
	"walk_plain": ["narrator", "Ten thousand stand on the plain, and all of them are dark. Raise the ember."],
	"walk_rise": ["kiln", "Rise. All of you. Rise."],

	"ford_brief_1": ["narrator", "The ford is burning. Kiln fell there this morning, and the line fell with them."],
	"ford_brief_2": ["narrator", "Now Kiln has risen, and Paragon is already across the river. Take back the ford. Then take Paragon's fire."],
	"ford_brief_3": ["paragon", "The god lives. You will kneel. Thank you."],
	"ford_start": ["kiln", "I burned here this morning. I will burn here again."],
	"ford_demand": ["paragon", "You carry a stolen flame. You have come to return it. Thank you."],
	"ford_iron": ["kiln", "The fallen are iron. Take the iron. Feed the fire."],
	"ford_come": ["paragon", "I have come for you, Kiln. You will lay down your fire."],
	"ford_wall": ["paragon", "One wall has fallen. My engines have not moved."],
	"ford_fall": ["paragon", "I fall, and I rise. You have seen it. Kneel."],
	"ford_open": ["kiln", "The way is open. I can feel the warmth from here."],
	"ford_mercy": ["paragon", "My engines live by this fire. You will spare them."],
	"ford_answer": ["kiln", "Mine are freezing. No."],
	"ford_end_1": ["narrator", "The faithful did not run. They stood in their ranks until the cold took them."],
	"ford_end_2": ["paragon", "You doubt, Kiln. My fire is inside you now. We will correct that."],
	"ford_end_3": ["kiln", "Burn, then. My engines are warm again. That is enough."],

	"night_brief_1": ["narrator", "Two embers burn in Kiln now, and their light reaches far across the crust."],
	"night_brief_2": ["narrator", "Out of the dark comes Brood. Ten thousand children are freezing, and Kiln is warm. Raise the guns. Hold the Core."],
	"night_brief_3": ["brood", "There is warmth ahead, my little ones. Go and take it."],
	"night_start": ["kiln", "They have seen our light. Let them come."],
	"night_walls": ["paragon", "You will build walls here. I have already chosen the place."],
	"night_wave": ["brood", "Go, my little ones. Stay close together."],
	"night_fly": ["brood", "Fly, Oda. Burn them all, and come home."],
	"night_hollow": ["kiln", "They are hollow with cold, and still they come."],
	"night_eldest": ["brood", "Now come my eldest. They never learned to be afraid."],
	"night_core": ["paragon", "The Core burns. You will protect it. Now."],
	"night_come": ["brood", "You burned them all. Now I come myself."],
	"night_oda": ["brood", "Oda would have been the god. You cannot know."],
	"night_end_1": ["narrator", "Brood carried the ember in their own body. It was almost out. Ten thousand had lived by it."],
	"night_end_2": ["brood", "So many cold engines, Kiln. Let me hold them."],
	"night_end_3": ["kiln", "Nobody can hold them. There is only the fire."],

	"foundry_brief_1": ["narrator", "Three embers, and still the cold comes closer. Beyond the wrecks stands a foundry from the time of the god."],
	"foundry_brief_2": ["narrator", "Barrow has found it, and feeds it with the dead. Raise an army. Take Barrow's fire."],
	"foundry_brief_3": ["barrow", "Come to me, broken ones. You will march again."],
	"foundry_start": ["kiln", "I know this place. I lit it, before the night."],
	"foundry_rest": ["barrow", "So many walk with you, Kiln. Soon they will rest with me."],
	"foundry_names": ["brood", "Cast them quickly. I will give each one a name."],
	"foundry_wrecks": ["barrow", "Do not wake them. They are mine to carry."],
	"foundry_army": ["paragon", "That is an army. You will lead it as I would."],
	"foundry_fall": ["barrow", "Broken again. It does not hurt. It never hurts."],
	"foundry_warm": ["barrow", "Every wreck is still warm, Kiln. Have you never asked why?"],
	"foundry_carry": ["kiln", "Rest now, Barrow. I will carry them."],
	"foundry_end_1": ["narrator", "The foundry burns for Kiln. Four fires live in one chest, and they do not agree."],
	"foundry_end_2": ["barrow", "Be still, Kiln. Listen. Something knocks under the iron."],
	"foundry_end_3": ["narrator", "And far across the crust, a bell begins to toll."],
	"foundry_end_4": ["toll", "Three strikes for the wall. The fourth is for you."],

	"fallen": ["narrator", "Kiln has fallen. The fire calls them back."],
	"lost": ["narrator", "The ember is out. Ten thousand engines stand still."],
}

## A picture, the line that is spoken over it, and how the camera moves: from one zoom and
## place to another. `tools/make_campaign_pictures.gd` makes the pictures.
const PROLOGUE := [
	["intro_god", "prologue_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.35)],
	["story_feed", "prologue_2", Vector3(1.08, 0.5, 0.6), Vector3(1.0, 0.5, 0.5)],
	["intro_dead", "prologue_3", Vector3(1.08, 0.2, 0.4), Vector3(1.03, 0.6, 0.5)],
	["story_torn", "prologue_4", Vector3(1.0, 0.5, 0.5), Vector3(1.1, 0.5, 0.5)],
	["story_host", "prologue_5", Vector3(1.1, 0.5, 0.5), Vector3(1.0, 0.5, 0.5)],
	["story_failing", "prologue_6", Vector3(1.0, 0.5, 0.5), Vector3(1.12, 0.5, 0.55)],
	["intro_march", "prologue_7", Vector3(1.09, 0.5, 0.9), Vector3(1.02, 0.5, 0.5)],
	["story_faithful", "prologue_8", Vector3(1.0, 0.3, 0.5), Vector3(1.08, 0.7, 0.5)],
	["intro_rise", "prologue_9", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.3)],
]

## The parts of the prologue that the walk does not show.
const AFTER_WALK := 5

## The first level. It is no match, see `Walk`.
const WALK := {
	"title": "The Furnace",
	"kind": "The night the fire died",
	"about": "Walk into the furnace and carry the ember out. Nobody fights here. Decide how many follow you.",
	"picture": "story_feed",
}

const MISSIONS := [
	{
		"key": "ford",
		"title": "The Ford",
		"enemy": GameSim.PARAGON,
		"kind": "Lane battle",
		"about": "Fight in front of your waves. Break the bastions on the road, one after the other.",
		"picture": "story_ford",
		"intro": [
			["story_ford", "ford_brief_1", Vector3(1.0, 0.5, 0.5), Vector3(1.07, 0.3, 0.5)],
			["story_ford", "ford_brief_2", Vector3(1.07, 0.3, 0.5), Vector3(1.12, 0.8, 0.5)],
			["story_faithful", "ford_brief_3", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.4)],
		],
		"outro": [
			["story_silent", "ford_end_1", Vector3(1.1, 0.5, 0.6), Vector3(1.0, 0.5, 0.5)],
			["story_torn", "ford_end_2", Vector3(1.0, 0.5, 0.5), Vector3(1.06, 0.5, 0.5)],
			["story_torn", "ford_end_3", Vector3(1.06, 0.5, 0.5), Vector3(1.12, 0.5, 0.5)],
		],
	},
	{
		"key": "night",
		"title": "The Long Night",
		"enemy": GameSim.BROOD,
		"kind": "Defense",
		"about": "Build turrets and repair pads. Eight waves come on two lanes, and then Brood.",
		"picture": "story_brood",
		"intro": [
			["story_host", "night_brief_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.5)],
			["story_brood", "night_brief_2", Vector3(1.1, 0.5, 0.6), Vector3(1.0, 0.5, 0.5)],
			["story_brood", "night_brief_3", Vector3(1.0, 0.5, 0.5), Vector3(1.12, 0.5, 0.55)],
		],
		"outro": [
			["story_cradle", "night_end_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.5)],
			["story_cradle", "night_end_2", Vector3(1.08, 0.5, 0.5), Vector3(1.14, 0.5, 0.5)],
			["story_torn", "night_end_3", Vector3(1.0, 0.5, 0.5), Vector3(1.1, 0.5, 0.5)],
		],
	},
	{
		"key": "foundry",
		"title": "The Cold Foundry",
		"enemy": GameSim.BARROW,
		"kind": "War of armies",
		"about": "Build factories, make an army and lead it. The metal lies in the passes.",
		"picture": "story_foundry",
		"intro": [
			["story_foundry", "foundry_brief_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.4)],
			["story_foundry", "foundry_brief_2", Vector3(1.08, 0.5, 0.4), Vector3(1.12, 0.5, 0.7)],
			["story_foundry", "foundry_brief_3", Vector3(1.12, 0.5, 0.7), Vector3(1.18, 0.5, 0.8)],
		],
		"outro": [
			["story_four", "foundry_end_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.4)],
			["story_four", "foundry_end_2", Vector3(1.08, 0.5, 0.4), Vector3(1.14, 0.5, 0.7)],
			["story_bell", "foundry_end_3", Vector3(1.0, 0.5, 0.5), Vector3(1.06, 0.5, 0.5)],
			["story_bell", "foundry_end_4", Vector3(1.06, 0.5, 0.5), Vector3(1.14, 0.5, 0.4)],
		],
	},
]

## The rest of the story, which cannot be played yet: the acts and their missions.
const LATER := [
	["Act two: The Bell", ["The Siege", "The List", "The Caged Storm"]],
	["Act three: The Last Fire", ["The Sleepers", "The Voices", "The Choice"]],
]

## Two for each mission, in the order of `Gift` in `rust/sim/src/mission.rs`.
const GIFTS := [
	["The undying", "When Kiln falls, Kiln returns in half the time."],
	["Obedience", "All your units and buildings do 15% more damage."],
	["Care", "Units and buildings near Kiln repair themselves."],
	["Haste", "Units and buildings are finished 30% sooner."],
	["The maw", "Kiln reclaims wrecks from 60% further away."],
	["Nothing wasted", "Wrecks give you 30% more metal."],
]

## What the menu does as soon as it is visible again: "retry", "outro" or "walked", and the
## mission.
static var next: Array = []

static var _file: ConfigFile


static func kind_of(speaker: String) -> int:
	return NARRATOR if speaker == "narrator" else Commanders.find(speaker.capitalize())


static func voice(line: String) -> AudioStream:
	return load("res://game/campaign/voice/%s.ogg" % line)


static func picture(name: String) -> Texture2D:
	return load("res://game/ui/%s.webp" % name)


# ------------------------------------------------------------------------ progress


static func _saved() -> ConfigFile:
	if not _file:
		_file = ConfigFile.new()
		# Without a file, the story has not begun.
		_file.load(FILE)
	return _file


static func has_heard_prologue() -> bool:
	return _saved().get_value("story", "prologue", false)


static func hear_prologue() -> void:
	_write("story", "prologue", true)


static func has_walked() -> bool:
	return _saved().get_value("walk", "done", false)


## Remember who came out of the furnace: how many, and whether Oda did.
static func finish_walk(saved: int, has_oda: bool) -> void:
	_write("walk", "done", true)
	_write("walk", "saved", saved)
	_write("walk", "oda", has_oda)


static func walk_saved() -> int:
	return _saved().get_value("walk", "saved", 0)


static func is_won(mission: int) -> bool:
	return _saved().get_value("won", MISSIONS[mission].key, false)


static func win(mission: int) -> void:
	_write("won", MISSIONS[mission].key, true)


static func is_open(mission: int) -> bool:
	return mission == 0 or is_won(mission - 1)


## 0 or 1 for the chosen gift of a mission, or -1.
static func gift(mission: int) -> int:
	return _saved().get_value("gifts", MISSIONS[mission].key, -1)


static func choose_gift(mission: int, choice: int) -> void:
	_write("gifts", MISSIONS[mission].key, choice)


## One bit for each gift that the player has.
static func gifts() -> int:
	var bits := 0
	for mission in MISSIONS.size():
		if is_won(mission) and gift(mission) >= 0:
			bits |= 1 << (mission * 2 + gift(mission))
	return bits


static func _write(section: String, key: String, value: Variant) -> void:
	_saved().set_value(section, key, value)
	_saved().save(FILE)
