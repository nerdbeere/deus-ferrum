class_name Language
## The language of the interface. English is in the code; every other language has a file in
## `game/locale`, which `project.godot` lists. See `docs/translation.md`.

const NAMES := { "en": "English", "de": "Deutsch" }
const DECIMAL_SIGNS := { "de": "," }
## What the server and the connection say with something filled in, as in the Rust code. They
## arrive in English, because an old game has to understand a new server.
const FILLED_IN: Array[String] = [
	"Could not host: %s",
	"The game cannot find %s. Check the address and your connection.",
	"No answer from %s (%s).",
	"This needs version %s, you have %s. Restart the game to update it.",
	"The server still has version %s, you have %s. Try again later.",
	"There is no match with the code %s.",
	"The server cannot open another room: %s",
]


## The one from the settings, or the one of the system. Returns whether it is a new one.
static func apply() -> bool:
	var wanted := choose(Settings.read("display/language"), OS.get_locale_language())
	if TranslationServer.get_locale() == wanted:
		return false
	TranslationServer.set_locale(wanted)
	return true


## `chosen` is empty as long as the player leaves it to the system.
static func choose(chosen: String, system: String) -> String:
	for language: String in [chosen, system]:
		if language in NAMES:
			return language
	return "en"


## With one digit after the decimal sign.
static func decimal(value: float) -> String:
	return ("%.1f" % value).replace(".", DECIMAL_SIGNS.get(TranslationServer.get_locale(), "."))


## A message of the server or the connection. Those without anything filled in stay as they
## are: labels translate them.
static func from_server(text: String) -> String:
	for pattern in FILLED_IN:
		var values := _filled_in(text, pattern)
		if not values.is_empty():
			return String(TranslationServer.translate(pattern)) % values
	return text


## What stands in place of every %s, or nothing if the text is a different one.
static func _filled_in(text: String, pattern: String) -> Array[String]:
	var parts := pattern.split("%s")
	var values: Array[String] = []
	if not text.begins_with(parts[0]):
		return values
	var from := parts[0].length()
	for i in range(1, parts.size()):
		var is_last := i == parts.size() - 1
		var to := text.length() - parts[i].length() if is_last else text.find(parts[i], from)
		if to < from or text.substr(to, parts[i].length()) != parts[i]:
			return []
		values.append(text.substr(from, to - from))
		from = to + parts[i].length()
	return values
