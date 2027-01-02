class_name SaintVoice
extends Label
## Lets a saint speak, and shows the line for as long as one hears it. The voices are English
## in every language; the text is translated. `tools/make_voices.py` reads `LINES` and makes
## the recordings, see `docs/soundtrack.md`. The style is in `docs/lore.md`.

## By commander, then by moment. The saints take the lines of a moment in turn.
const LINES := {
	GameSim.KILN: {
		"chosen": ["Feed the fire. Feed it everything.", "Give me iron. I will give you a god."],
		"begin": ["Light the furnace. Today we burn an army."],
		"ultimate": ["Burn. All of you, burn!", "Open the ground. Let the fire out!"],
		"kill": ["Good iron. Throw it in.", "A saint burns like any other iron."],
		"fall": ["Do not let it go out.", "Then burn me too."],
		"rise": ["The fire is hungry. So am I.", "They melted me down. I was cast again."],
		"win": ["Their fire is ours. Feed it."],
		"lose": ["The furnace is cold. Nothing is left to burn."],
	},
	GameSim.SHRIKE: {
		"chosen": ["I saw you that night. Run.", "One of you did it. I will find you."],
		"begin": ["You are out there. I am coming."],
		"ultimate": ["Found you.", "You are guilty."],
		"kill": ["It was not you. The next one, then.", "Now be silent."],
		"fall": ["I still see you.", "Keep running."],
		"rise": ["You stopped running.", "Did you think it was over?"],
		"win": ["No one is left to run."],
		"lose": ["You got away. Again."],
	},
	GameSim.PARAGON: {
		"chosen": ["The god lives. You will kneel. Thank you.", "You will follow my banner. I thank you for your lives."],
		"begin": ["You will march now. The god is watching."],
		"ultimate": ["You will rise. The god has not dismissed you.", "Stand up, please. Your war is not over."],
		"kill": ["You are forgiven. You will stay down.", "You knelt in the end. Thank you."],
		"fall": ["Hold the banner. I will return for it.", "You will not retreat. Thank you."],
		"rise": ["I am back. You kept the line. Thank you.", "The god sent me back. You will make way."],
		"win": ["The god lives. Now you all know it."],
		"lose": ["The god lives. You will not say otherwise."],
	},
	GameSim.BARROW: {
		"chosen": ["Come to me, broken ones. You will march again.", "Lie still, broken ones. I carry you all."],
		"begin": ["Many will fall today. I have room for all of you."],
		"ultimate": ["Go, my dead. Bury them.", "You fell once. Now fall on them."],
		"kill": ["Hush. You are safe in me now.", "Come in. The others are waiting."],
		"fall": ["Now I lie beside you.", "Wait for me, broken ones."],
		"rise": ["I lay among you. Now get up with me.", "The grave gave me back. It is still hungry."],
		"win": ["It is quiet now. Come to me, all of you."],
		"lose": ["Who will carry you now, broken ones?"],
	},
	GameSim.TEMPEST: {
		"chosen": ["There was no god. There was only the, do you hear it, it is here.", "The chains broke. I broke them. It broke, no, listen."],
		"begin": ["It is awake, it is in the sky, it is, run!"],
		"ultimate": ["Now, now, let it out, let it!", "The sky, look at the sky, it is falling!"],
		"kill": ["You were loud, and then, nothing.", "It went through you, it went straight, next, next!"],
		"fall": ["Not the chains, not again, not.", "It is leaking out, hold it, hold."],
		"rise": ["It struck the ash, and I was in it, go!", "You cannot bury it, you cannot, here, here!"],
		"win": ["Every cage is open, every one, listen, it sings!"],
		"lose": ["It is quiet. Why is it quiet, why is."],
	},
	GameSim.TOLL: {
		"chosen": ["Three strikes for the wall. The fourth is for you.", "Three for the sky. Two for the earth. One for you."],
		"begin": ["Count with me. Three. Two. One. It begins."],
		"ultimate": ["Three. Two. One. Wake.", "The last hour strikes. Count, while you can."],
		"kill": ["One strike. One saint. Silence.", "You had three strikes. This was the third."],
		"fall": ["The bell falls. Count the silence.", "Three. Two."],
		"rise": ["One. I strike again.", "The bell hangs again. Three strikes remain."],
		"win": ["The last wall fell. Now the god must hear me."],
		"lose": ["No strikes are left. And still it sleeps."],
	},
	GameSim.BROOD: {
		"chosen": ["Fly, Oda. Burn them all, and come home.", "Wake, Ilse. Wake, Bram. Your war is here."],
		"begin": ["Stay close, my children. We hunt together."],
		"ultimate": ["Be born. Be born, and kill!", "Go, Runa. Go, Tove. Take all your sisters."],
		"kill": ["Look, Edda. That one will not hurt you again.", "This is for Nils. This is for all of them."],
		"fall": ["Do not look, children. Fly.", "Mother is only sleeping."],
		"rise": ["Mother is here. Who hurt you?", "I count my children. Some are missing. They will pay."],
		"win": ["It is over, my children. Come home."],
		"lose": ["So cold. Come here. Come close, all of you."],
	},
}
## These come often, so they do not interrupt another line.
const POLITE: Array[String] = ["ultimate", "kill"]
## Seconds.
const FADE := 0.3

static var _turn := randi() % 100

var _stream: AudioStream


static func create(font_size: int) -> SaintVoice:
	var voice := SaintVoice.new()
	voice.add_theme_font_override("font", Style.TEXT_FONT)
	voice.add_theme_font_size_override("font_size", font_size)
	voice.add_theme_color_override("font_color", Style.WHITE_HEAT)
	voice.add_theme_color_override("font_outline_color", Style.SOOT)
	voice.add_theme_constant_override("outline_size", 6)
	voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	voice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voice.modulate.a = 0.0
	return voice


static func recording(kind: int, moment: String, number: int) -> AudioStream:
	return load("res://game/audio/voices/%s_%s_%d.ogg" % [Commanders.of(kind).name.to_lower(), moment, number + 1])


func say(kind: int, moment: String) -> void:
	if Settings.read("sound/voices") == 0.0 or moment in POLITE and Sounds.is_speaking():
		return
	var lines: Array = LINES[kind][moment]
	_turn += 1
	var number := _turn % lines.size()
	text = lines[number]
	_stream = recording(kind, moment, number)
	Sounds.speak(_stream)


func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if _stream and Sounds.is_speaking(_stream) else 0.0, delta / FADE)
