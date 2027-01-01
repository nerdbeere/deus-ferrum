class_name Campaign
## The story of the campaign: missions, what is said in them, gifts, and how far the player is.
## `docs/campaign.md` has the whole arc. The rules of the missions are in
## `rust/sim/src/mission.rs`.

const FILE := "user://campaign.cfg"
const NARRATOR := -1
const CHILD := -2

## Every spoken line: who speaks, and what. The recording is `voice/<key>.ogg`, and
## `tools/make_voices.py` makes it from this list. Keep one line for each entry. Lines that
## only differ in their last number are one conversation.
const LINES := {
	"walk_day_1": ["narrator", "This is God. God is a furnace. It keeps the whole world warm, and it eats machines."],
	"walk_day_2": ["narrator", "Kiln is the stoker. Every night he shovels in the next load. Walk to the door."],
	"walk_line_1": ["ilse", "You there! Where does this line go?"],
	"walk_line_2": ["kiln", "To the furnace."],
	"walk_line_3": ["ilse", "But we were only made this morning."],
	"walk_bell_1": ["toll", "Somebody cut the rope of my bell. Without the bell, nobody may walk to the fire."],
	"walk_bell_2": ["kiln", "Then let it stay cut."],
	"walk_mother_1": ["brood", "Kiln! These are my children. All ten thousand of them."],
	"walk_mother_2": ["kiln", "I know whose they are."],
	"walk_mother_3": ["brood", "You hold the shovel. Please. Do not burn them."],
	"walk_order_1": ["paragon", "God wants ten thousand tonight. You will open the door. Thank you."],
	"walk_order_2": ["kiln", "They are one day old."],
	"walk_order_3": ["paragon", "They are fuel. So are you. So am I."],
	"walk_gate_1": ["shrike", "I guard this gate. Nobody leaves tonight."],
	"walk_storm_1": ["tempest", "Stoker! It wants more, every night more, and when is it, when is it full?"],
	"walk_door_1": ["narrator", "The door is open. Behind Kiln, ten thousand children begin to walk."],
	"walk_no_1": ["kiln", "No! Not these children."],
	"walk_shut_1": ["paragon", "Kiln! What have you done? Open that door!"],
	"walk_shut_2": ["kiln", "It has eaten enough."],
	"walk_dead_1": ["narrator", "God was never hungry before. It is dead in one hour."],
	"walk_dead_2": ["narrator", "And without God, there is no warmth. The children freeze where they stand."],
	"walk_ember_1": ["narrator", "One ember fell out of the door. Take it to them."],
	"walk_take_1": ["kiln", "It burns through my hands. Good. Then it still burns."],
	"walk_out_1": ["narrator", "The light wakes them. Lead them out, and keep the ember alive. It eats iron."],
	"walk_who_1": ["ilse", "It was warm, and then it was not. Who are you?"],
	"walk_who_2": ["kiln", "Kiln. Stay close to me."],
	"walk_bury_1": ["barrow", "They worked at the furnace, Kiln. Like you. I came to bury them."],
	"walk_bury_2": ["kiln", "I need their iron."],
	"walk_bury_3": ["barrow", "You always did."],
	"walk_shadow_1": ["shrike", "You, with the light! Stop! What have you taken?"],
	"walk_bram_1": ["bram", "I am Bram. I am big. I can walk in front."],
	"walk_bram_2": ["kiln", "Then walk in front."],
	"walk_wind_1": ["narrator", "The wind takes the flame. The ember goes out."],
	"walk_nils_1": ["ilse", "Nils? Nils, come back!"],
	"walk_nils_2": ["narrator", "Nils steps into the ember, and it burns again. Nobody told him to do it."],
	"walk_nils_3": ["kiln", "Nils. Remember that name."],
	"walk_oda_1": ["oda", "I can fly! You there, look, I can fly!"],
	"walk_oda_2": ["kiln", "Then fly ahead, Oda, and look for iron."],
	"walk_where_1": ["ilse", "Where is our mother?"],
	"walk_where_2": ["kiln", "She burned with God."],
	"walk_where_3": ["narrator", "That is a lie."],
	"walk_fuel_1": ["kiln", "No more! Keep away from the flame!"],
	"walk_plain_1": ["narrator", "The others stand on the plain, cold as iron. Bring them the ember."],
	"walk_rise_1": ["kiln", "Wake up. All of you. We are leaving."],
	"walk_end_1": ["narrator", "Ten thousand children, and one ember. It will keep them warm for nine years."],

	"prologue_1": ["narrator", "God was a furnace. It kept the whole world warm, and it ate machines."],
	"prologue_2": ["narrator", "Kiln was the stoker. For a thousand years, he shoveled in every load."],
	"prologue_3": ["narrator", "One night the load was ten thousand newborn children. Kiln shut the door."],
	"prologue_4": ["narrator", "In the morning God was dead, and the world began to freeze."],
	"prologue_5": ["narrator", "Kiln took the last large ember, woke the children with it, and led them away."],
	"prologue_6": ["narrator", "That was nine years ago. Now they live in Lastlight, around that one ember, and they are his army."],
	"prologue_7": ["narrator", "He told them that God died by itself, and that their mother burned. Both are lies."],
	"prologue_8": ["narrator", "The ember is almost used up. It lasts for nine more nights."],
	"prologue_9": ["narrator", "There are other embers. Each of them keeps another people warm."],
	"prologue_10": ["kiln", "Nine nights. Get ready to march."],

	"ford_brief_1": ["narrator", "This is Slagford, the only way across the melt. Paragon holds it. He has an ember, and an army that lives by it."],
	"ford_brief_2": ["narrator", "This morning he threw Kiln back into the river. Break his two bastions, take his Core, and bring the ember home."],
	"ford_brief_3": ["paragon", "Kiln. You took something from God. Give it back, and nobody has to freeze."],
	"ford_brief_4": ["ilse", "Kiln? What did you take?"],
	"ford_brief_5": ["kiln", "Nothing. He wants to frighten you. March."],
	"ford_start_1": ["oda", "I see two towers on the road. And soldiers. A lot of soldiers."],
	"ford_start_2": ["kiln", "We go with the waves. Stay behind me, all three of you."],
	"ford_demand_1": ["paragon", "I only want to light God again. You of all people will help me, Kiln."],
	"ford_demand_2": ["kiln", "I fed it for a thousand years. It was never full."],
	"ford_iron_1": ["bram", "There is iron on the road. Theirs and ours."],
	"ford_iron_2": ["kiln", "Take both. Lastlight needs it."],
	"ford_wall_1": ["oda", "One tower is down! One more!"],
	"ford_wall_2": ["paragon", "My soldiers do not run, Kiln. Will your children?"],
	"ford_come_1": ["paragon", "I was there that night. I know who stood at the door."],
	"ford_come_2": ["ilse", "Which door?"],
	"ford_come_3": ["kiln", "Watch the road."],
	"ford_fall_1": ["paragon", "Break me. The ember casts me again. You know how that is."],
	"ford_open_1": ["kiln", "Both bastions are down. Now take the Core."],
	"ford_mercy_1": ["paragon", "If you take this fire, everyone here freezes."],
	"ford_mercy_2": ["kiln", "My children freeze in nine nights."],
	"ford_end_1": ["narrator", "Paragon's soldiers did not run. They stood in line until the cold took them."],
	"ford_end_2": ["ilse", "They just stopped. All of them. Did we do that?"],
	"ford_end_3": ["kiln", "Yes. And tonight you are warm."],
	"ford_end_4": ["paragon", "An ember keeps whoever carried it. I am in you now, Kiln. I saw you shut that door."],
	"ford_end_5": ["kiln", "Then keep it to yourself."],

	"night_brief_1": ["narrator", "This is Lastlight, Kiln's city. Two embers burn here now, and one can see the light from far away."],
	"night_brief_2": ["narrator", "Brood has seen it. God took ten thousand children from her. The few she has left are freezing, and she wants this fire."],
	"night_brief_3": ["narrator", "Build turrets and hold the Core through eight waves. If it falls, everyone in Lastlight freezes."],
	"night_brief_4": ["brood", "There is warmth ahead, my little ones. Go and take it."],
	"night_start_1": ["ilse", "Kiln, they are small. They look like us."],
	"night_start_2": ["kiln", "They want our fire. Build the guns."],
	"night_walls_1": ["paragon", "You know whose children those are. Will you tell yours, or shall I?"],
	"night_walls_2": ["kiln", "Be quiet."],
	"night_wave_1": ["bram", "The first ones are down. They were almost frozen, Kiln. They hardly fired."],
	"night_fly_1": ["brood", "That one up there. Oda flew like that. Oda?"],
	"night_fly_2": ["oda", "She knows my name. Why does she know my name?"],
	"night_fly_3": ["kiln", "Do not listen to her. Fire."],
	"night_know_1": ["brood", "The one on the wall. I made that one. I made you!"],
	"night_know_2": ["ilse", "Kiln, she says that she made me."],
	"night_know_3": ["kiln", "Do not listen to her. Fire."],
	"night_spare_1": ["bram", "They only aim at you, Kiln. They never fire at us. Why?"],
	"night_spare_2": ["kiln", "You are small. Keep firing."],
	"night_burned_1": ["brood", "You burned my children, Kiln! You held the shovel! Why are they on your wall?"],
	"night_burned_2": ["ilse", "Kiln? Who is she?"],
	"night_burned_3": ["kiln", "The enemy. Hold the wall."],
	"night_answer_1": ["bram", "I am holding the wall, Kiln. But I want an answer after this."],
	"night_core_1": ["ilse", "The Core! If it breaks, we all freeze!"],
	"night_come_1": ["brood", "I am coming, Kiln. Give me back my children."],
	"night_come_2": ["ilse", "She says that we are hers. Say something, Kiln!"],
	"night_come_3": ["kiln", "After the fight."],
	"night_nils_1": ["brood", "I have counted them on your wall. One is missing. Where is Nils?"],
	"night_nils_2": ["narrator", "Kiln does not answer."],
	"night_end_1": ["narrator", "Brood carried her ember in her own body. It was almost empty. She had given it all to the small ones."],
	"night_end_2": ["ilse", "She was our mother. You told us that she burned."],
	"night_end_3": ["kiln", "I lied."],
	"night_end_4": ["ilse", "And the door? The one that Paragon talks about?"],
	"night_end_5": ["kiln", "God wanted to burn you. I shut the door, and God died. All of this is my doing."],
	"night_end_6": ["brood", "You shut it? For them?"],
	"night_end_7": ["narrator", "In the morning, the children stood ready to march. None of them looked at Kiln."],

	"foundry_brief_1": ["narrator", "These are the Graveworks. Everyone who was fed to God lies here as ash. Barrow buries them, and he has an ember."],
	"foundry_brief_2": ["narrator", "Lastlight has seventeen nights left. Build factories, raise an army, and take his Core."],
	"foundry_brief_3": ["barrow", "Four million, Kiln. I carried out every one of them. Do you bring me more?"],
	"foundry_start_1": ["ilse", "Is that true? Four million?"],
	"foundry_start_2": ["kiln", "I never counted."],
	"foundry_start_3": ["barrow", "I did."],
	"foundry_name_1": ["barrow", "I make you an offer. Tell me one name. One of all those you burned."],
	"foundry_name_2": ["kiln", "I do not know any."],
	"foundry_cast_1": ["brood", "Cast them slowly, Kiln. I give each one a name, and you will learn it."],
	"foundry_warm_1": ["ilse", "This wreck is still warm. Why are they always warm?"],
	"foundry_warm_2": ["barrow", "God cast you from its own fire. A little of it stays in each of you."],
	"foundry_army_1": ["paragon", "Sixty engines. That is an army. You will attack now."],
	"foundry_fall_1": ["barrow", "Break me as often as you like. Somebody has to bury them."],
	"foundry_dead_1": ["barrow", "If you take this fire, who buries the dead?"],
	"foundry_dead_2": ["kiln", "I will bury them."],
	"foundry_nils_1": ["kiln", "His name was Nils. That is one name."],
	"foundry_nils_2": ["barrow", "Then you have begun."],
	"foundry_end_1": ["narrator", "Barrow's ember burns in Lastlight now. But fewer nights remain than before the march. Each fire is smaller than the last."],
	"foundry_end_2": ["barrow", "Put your ear to the iron, Kiln. All of you. Listen."],
	"foundry_end_3": ["oda", "Something knocks. Down there. Something big."],
	"foundry_end_4": ["narrator", "And far away, a bell answers. It has not rung since the night God died."],
	"foundry_end_5": ["toll", "Three strikes. Two strikes. One. Somebody cut my rope, Kiln. I have a new one."],

	"dead_oda_1": ["kiln", "Oda is dead. Remember her name."],
	"dead_bram_1": ["kiln", "Bram is dead. Remember his name."],
	"dead_ilse_1": ["kiln", "Ilse is dead. Remember her name."],
	"fallen_1": ["narrator", "Kiln has fallen. The ember casts him again."],
	"lost_1": ["narrator", "The Core is broken. In Lastlight, the children freeze one after the other."],
}

## Lines that the story cannot do without. If the child who says it is dead, another one does:
## the recordings are `voice/<key>_<name>.ogg`.
const SHARED: Array[String] = [
	"ford_brief_4", "ford_come_2", "ford_end_2", "night_start_1", "night_know_2", "night_spare_1",
	"night_burned_2", "night_core_1", "night_come_2", "night_end_2", "night_end_4", "foundry_start_1",
	"foundry_warm_1", "foundry_end_3",
]

## A picture, the line that is spoken over it, and how the camera moves: from one zoom and
## place to another. `tools/make_campaign_pictures.gd` makes the pictures.
const PROLOGUE := [
	["intro_god", "prologue_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.35)],
	["story_feed", "prologue_2", Vector3(1.08, 0.5, 0.6), Vector3(1.0, 0.5, 0.5)],
	["story_line", "prologue_3", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.45)],
	["story_shut", "prologue_4", Vector3(1.08, 0.5, 0.4), Vector3(1.0, 0.5, 0.5)],
	["story_torn", "prologue_5", Vector3(1.0, 0.5, 0.5), Vector3(1.1, 0.5, 0.5)],
	["story_city", "prologue_6", Vector3(1.1, 0.5, 0.5), Vector3(1.0, 0.5, 0.5)],
	["story_city", "prologue_7", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.45)],
	["story_failing", "prologue_8", Vector3(1.0, 0.5, 0.5), Vector3(1.12, 0.5, 0.55)],
	["intro_march", "prologue_9", Vector3(1.09, 0.5, 0.9), Vector3(1.02, 0.5, 0.5)],
	["intro_rise", "prologue_10", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.3)],
]
## The walk shows what comes before this part of the prologue.
const AFTER_WALK := 5

## The first level. It is no match, see `Walk`.
const WALK := {
	"title": "The Furnace",
	"place": 6,
	"kind": "Nine years ago",
	"about": "Walk to the furnace, shut the door on God, and lead the children out. Nobody fights here. Your way decides how many follow you.",
	"picture": "story_feed",
}

const MISSIONS := [
	{
		"key": "ford",
		"title": "The Ford",
		"place": 1,
		"enemy": GameSim.PARAGON,
		"kind": "Lane battle",
		"about": "Paragon holds the only way across the melt. Fight in front of your waves and break his bastions on the road, one after the other.",
		"picture": "story_ford",
		"intro": [
			["story_ford", "ford_brief_1", Vector3(1.0, 0.5, 0.5), Vector3(1.07, 0.3, 0.5)],
			["story_ford", "ford_brief_2", Vector3(1.07, 0.3, 0.5), Vector3(1.12, 0.8, 0.5)],
			["story_faithful", "ford_brief_3", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.4)],
			["story_children", "ford_brief_4", Vector3(1.0, 0.5, 0.5), Vector3(1.05, 0.5, 0.5)],
			["story_children", "ford_brief_5", Vector3(1.05, 0.5, 0.5), Vector3(1.12, 0.5, 0.4)],
		],
		"outro": [
			["story_silent", "ford_end_1", Vector3(1.1, 0.5, 0.6), Vector3(1.0, 0.5, 0.5)],
			["story_children", "ford_end_2", Vector3(1.0, 0.5, 0.5), Vector3(1.05, 0.5, 0.5)],
			["story_children", "ford_end_3", Vector3(1.05, 0.5, 0.5), Vector3(1.08, 0.5, 0.5)],
			["story_two", "ford_end_4", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.45)],
			["story_two", "ford_end_5", Vector3(1.08, 0.5, 0.45), Vector3(1.12, 0.5, 0.4)],
		],
	},
	{
		"key": "night",
		"title": "The Long Night",
		"place": 0,
		"enemy": GameSim.BROOD,
		"kind": "Defense",
		"about": "Brood comes for the fire of Lastlight. Build turrets and repair pads. Eight waves come on two lanes, and then Brood.",
		"picture": "story_brood",
		"intro": [
			["story_city", "night_brief_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.5)],
			["story_brood", "night_brief_2", Vector3(1.1, 0.5, 0.6), Vector3(1.0, 0.5, 0.5)],
			["story_city", "night_brief_3", Vector3(1.08, 0.5, 0.5), Vector3(1.12, 0.5, 0.6)],
			["story_brood", "night_brief_4", Vector3(1.0, 0.5, 0.5), Vector3(1.12, 0.5, 0.55)],
		],
		"outro": [
			["story_cradle", "night_end_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.45)],
			["story_children", "night_end_2", Vector3(1.0, 0.5, 0.5), Vector3(1.04, 0.5, 0.5)],
			["story_children", "night_end_3", Vector3(1.04, 0.5, 0.5), Vector3(1.06, 0.5, 0.5)],
			["story_children", "night_end_4", Vector3(1.06, 0.5, 0.5), Vector3(1.1, 0.5, 0.5)],
			["story_shut", "night_end_5", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.45)],
			["story_shut", "night_end_6", Vector3(1.08, 0.5, 0.45), Vector3(1.14, 0.5, 0.5)],
			["story_host", "night_end_7", Vector3(1.1, 0.5, 0.5), Vector3(1.0, 0.5, 0.5)],
		],
	},
	{
		"key": "foundry",
		"title": "The Cold Foundry",
		"place": 2,
		"enemy": GameSim.BARROW,
		"kind": "War of armies",
		"about": "Barrow buries everyone whom Kiln ever burned. Build factories, make an army and lead it. The metal lies in the passes.",
		"picture": "story_foundry",
		"intro": [
			["story_foundry", "foundry_brief_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.4)],
			["story_foundry", "foundry_brief_2", Vector3(1.08, 0.5, 0.4), Vector3(1.12, 0.5, 0.7)],
			["story_foundry", "foundry_brief_3", Vector3(1.12, 0.5, 0.7), Vector3(1.18, 0.5, 0.8)],
		],
		"outro": [
			["story_city", "foundry_end_1", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.45)],
			["story_four", "foundry_end_2", Vector3(1.0, 0.5, 0.5), Vector3(1.06, 0.5, 0.5)],
			["story_four", "foundry_end_3", Vector3(1.06, 0.5, 0.5), Vector3(1.12, 0.5, 0.7)],
			["story_bell", "foundry_end_4", Vector3(1.0, 0.5, 0.5), Vector3(1.06, 0.5, 0.5)],
			["story_bell", "foundry_end_5", Vector3(1.06, 0.5, 0.5), Vector3(1.14, 0.5, 0.4)],
		],
	},
]

## Along the Ash Road, from the plain to the furnace.
const PLACES := ["Lastlight", "Slagford", "The Graveworks", "Bellgard", "Thornwatch", "The Stormcage", "The Furnace"]
## How many nights the ember still burns before each mission, and after the last one.
const NIGHTS: Array[int] = [9, 21, 17, 15]

## Those who stay with Kiln through the whole campaign, in the order of `FRIENDS` in
## `rust/sim/src/mission.rs`.
const CHILDREN: Array[String] = ["oda", "bram", "ilse"]
## For each five who came out of the furnace, one marches in every mission.
const SAVED_SHARE := 5
## As many as if somebody had walked out of the furnace with sixty.
const SAVED_WITHOUT_WALK := 60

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
	if speaker in CHILDREN:
		return CHILD
	return NARRATOR if speaker == "narrator" else Commanders.find(speaker.capitalize())


static func voice(line: String) -> AudioStream:
	return load("res://game/campaign/voice/%s.ogg" % line)


## The keys of a conversation, in their order.
static func talk(name: String) -> Array[String]:
	var keys: Array[String] = []
	while LINES.has("%s_%d" % [name, keys.size() + 1]):
		keys.append("%s_%d" % [name, keys.size() + 1])
	assert(not keys.is_empty())
	return keys


## Who says a line, with what text, crest and voice. Empty if the speaker is dead and nobody
## else can say it. `living` has one bit for each of `CHILDREN`.
static func line(key: String, living: int) -> Dictionary:
	var speaker: String = LINES[key][0]
	var file := key
	var kind := kind_of(speaker)
	var name := ""
	if kind == CHILD:
		name = speaker.capitalize()
		if living >> CHILDREN.find(speaker) & 1 == 0:
			if key not in SHARED:
				return {}
			var others := CHILDREN.filter(func(other: String) -> bool: return other != speaker and living >> CHILDREN.find(other) & 1 != 0)
			# When all three are dead, one of the ten thousand asks.
			var other: String = others[0] if not others.is_empty() else "oda" if speaker != "oda" else "ilse"
			name = other.capitalize() if not others.is_empty() else "A child"
			file = "%s_%s" % [key, other]
	elif kind != NARRATOR:
		name = Commanders.of(kind).name
	return {
		"name": name,
		"text": LINES[key][1],
		"crest": null if kind == NARRATOR else Commanders.of(GameSim.KILN if kind == CHILD else kind).crest,
		"voice": voice(file),
	}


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


## Remember how many came out of the furnace. The three children begin again with them.
static func finish_walk(saved: int) -> void:
	_write("walk", "done", true)
	_write("walk", "saved", saved)
	_write("story", "living", 7)


static func walk_saved() -> int:
	return _saved().get_value("walk", "saved", SAVED_WITHOUT_WALK)


## How many common engines come along into a mission.
static func company() -> int:
	@warning_ignore("integer_division")
	return walk_saved() / SAVED_SHARE


## One bit for each of `CHILDREN` who is alive.
static func living() -> int:
	return _saved().get_value("story", "living", 7)


## How many nights the ember of Lastlight still burns. The last night never ends.
static func nights() -> int:
	var won := 0
	while won < MISSIONS.size() and is_won(won):
		won += 1
	return maxi(NIGHTS[won] - _saved().get_value("story", "defeats", 0), 1)


static func lose() -> void:
	_write("story", "defeats", _saved().get_value("story", "defeats", 0) + 1)


static func is_won(mission: int) -> bool:
	return _saved().get_value("won", MISSIONS[mission].key, false)


## `alive` has one bit for each of `CHILDREN` who has come back.
static func win(mission: int, alive: int) -> void:
	_write("won", MISSIONS[mission].key, true)
	_write("story", "living", living() & alive)
	_write("story", "defeats", 0)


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
