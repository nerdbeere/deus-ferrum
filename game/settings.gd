class_name Settings
## What the player can choose. Saved in one file and applied at once.

const FILE := "user://settings.cfg"
const DEFAULTS := {
	## Empty until the player has chosen one, see `NamePrompt`.
	"player/name": "",
	"online/own_server": "",
	## The last choice between online and LAN.
	"online/is_lan": false,
	## Whether the profile in Discord says what the player does.
	"online/discord": true,
	## Whether our server may save how well the game runs, and whether the player has answered
	## that question. See `SharePrompt` and `PerformanceRecorder`.
	"online/share_performance": false,
	"online/was_asked_to_share": false,
	## A name from `Commanders`.
	"player/commander": "Kiln",
	## How well new bots play: 0 is easy, 2 is hard.
	"player/bot_skill": 1,
	## A key from `Language.NAMES`, or empty for the one of the system.
	"display/language": "",
	## Whether the narrator speaks at every start.
	"display/story": true,
	"display/fullscreen": true,
	"display/vsync": false,
	"display/max_fps": 0,
	"display/render_scale": 1.0,
	"display/antialiasing": 2,
	"display/shadows": 2,
	"display/ui_scale": 1.0,
	## Times 32 pixels.
	"display/cursor_size": 1.5,
	## Whether the player sees and uses these, see `Chat`.
	"display/team_chat": true,
	"display/global_chat": true,
	"display/show_stats": false,
	## The damage of the own commander.
	"display/damage_numbers": true,
	## The damage that the own commander takes, see `Wounds`.
	"display/wounds": true,
	## Whether a text says what holds a commander, see `StatusSigns`.
	"display/status_texts": true,
	"sound/master": 0.8,
	"sound/world": 0.8,
	"sound/interface": 0.7,
	"sound/voices": 0.9,
	"sound/music": 0.5,
	"sound/quiet_in_background": true,
	"controls/edge_pan": true,
	"controls/pan_speed": 1.0,
	"controls/zoom_speed": 1.0,
	"controls/hold_to_aim": true,
	"controls/auto_attack": false,
	## Parts of the game that are not finished. All of them are off at first.
	"experiments/campaign": false,
}
## Description and default key of everything that has a key, by its place on the keyboard.
const KEYS := {
	"ability_1": ["Ability 1", KEY_Q],
	"ability_2": ["Ability 2", KEY_W],
	"ability_3": ["Ability 3", KEY_E],
	"ability_4": ["Ability 4", KEY_R],
	"attack": ["Attack", KEY_A],
	"stop": ["Stop", KEY_S],
	"build": ["Build menu", KEY_D],
	"recall": ["Return to the fountain", KEY_B],
	"statistics": ["Statistics (hold)", KEY_TAB],
	"item_1": ["Take card 1, or item 1", KEY_Z],
	"item_2": ["Take card 2, or item 2", KEY_X],
	"item_3": ["Take card 3, or item 3", KEY_C],
	"item_4": ["Unit or building 4", KEY_V],
	"item_5": ["Unit 5", KEY_G],
	"item_6": ["Building 6", KEY_N],
	"repeat": ["Repeat production", KEY_T],
	"upgrade": ["Specializations", KEY_U],
	"pause": ["Pause", KEY_P],
	"chat": ["Chat", KEY_ENTER],
	"jump": ["Go to the commander", KEY_SPACE],
	"follow": ["Camera follows", KEY_F],
	"help": ["Show the keybindings", KEY_H],
}
## These do nothing in Lanes matches, so the list of keys leaves them out.
const HIDDEN_KEYS: Array[String] = ["build", "item_4", "item_5", "item_6", "repeat"]
const SHADOW_SIZES := [0, 2048, 4096]
const SHADOW_FILTERS := [
	RenderingServer.SHADOW_QUALITY_HARD,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
]

static var _values := {}
## What the cursor has now.
static var _cursor_size := 0.0
static var _keys: Dictionary[String, int] = {}
static var _labels: Dictionary[String, String] = {}


static func read(name: String) -> Variant:
	if _values.is_empty():
		_load()
	return _values[name]


static func write(name: String, value: Variant) -> void:
	if read(name) == value:
		return
	_values[name] = value
	_save()
	apply()


## Use everything that is not read anew each time.
static func apply() -> void:
	if Language.apply():
		_labels.clear()
	var window: Window = (Engine.get_main_loop() as SceneTree).root
	# Tests run in a window, whatever the player chose. The editor may show the game in a tab.
	# The finished game already starts in fullscreen, see `project.godot`.
	if not Engine.is_embedded_in_editor() and "--windowed" not in OS.get_cmdline_user_args():
		var mode := Window.MODE_FULLSCREEN if read("display/fullscreen") else Window.MODE_WINDOWED
		if window.mode != mode:
			window.mode = mode
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if read("display/vsync") else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = read("display/max_fps")
	window.scaling_3d_scale = read("display/render_scale")
	window.msaa_3d = read("display/antialiasing")
	window.content_scale_factor = read("display/ui_scale")
	var shadows: int = SHADOW_SIZES[read("display/shadows")]
	if shadows > 0:
		RenderingServer.directional_shadow_atlas_set_size(shadows, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTERS[read("display/shadows")])
	Sounds.apply_volumes()
	_apply_cursor(read("display/cursor_size"))


static func _apply_cursor(size: float) -> void:
	if size == _cursor_size or DisplayServer.get_name() == "headless":
		return
	_cursor_size = size
	var arrow := _cursor(preload("res://game/ui/cursor.svg"), size)
	# In the pictures, which are 32 wide: the tip of the arrow and the middle of the cross.
	for shape: Input.CursorShape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(arrow, shape, Vector2(3, 3) * size)
	Input.set_custom_mouse_cursor(_cursor(preload("res://game/ui/cursor_attack.svg"), size), Input.CURSOR_CROSS, Vector2(16, 16) * size)


## The pictures are imported large, so that they stay sharp.
static func _cursor(picture: Texture2D, size: float) -> ImageTexture:
	var image := picture.get_image()
	image.resize(roundi(32 * size), roundi(32 * size), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


static func reset(section: String) -> void:
	for name: String in DEFAULTS:
		if name.begins_with(section + "/"):
			read(name)
			_values[name] = DEFAULTS[name]
	if section == "keys":
		for action: String in KEYS:
			_keys[action] = KEYS[action][1]
		_labels.clear()
	_save()
	apply()


# ------------------------------------------------------------------------ keys


## The action of a pressed key, or an empty text.
static func action_of(event: InputEventKey) -> String:
	if _keys.is_empty():
		_load()
	var key := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	var action: Variant = _keys.find_key(key)
	return action if action != null else ""


## What is printed on the key of an action, on this keyboard.
static func key_label(action: String) -> String:
	if _keys.is_empty():
		_load()
	if not _labels.has(action):
		var key := _keys[action] as Key
		if DisplayServer.get_name() != "headless":
			key = DisplayServer.keyboard_get_label_from_physical(key)
		_labels[action] = TranslationServer.translate(OS.get_keycode_string(key))
	return _labels[action]


## An action that already has this key gets the old one in exchange. False if the key
## has a fixed meaning.
static func set_key(action: String, key: Key) -> bool:
	if key >= KEY_0 and key <= KEY_9 or key in [KEY_ESCAPE, KEY_F11, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		return false
	var other: Variant = _keys.find_key(key)
	if other != null:
		_keys[other] = _keys[action]
	_keys[action] = key
	_labels.clear()
	_save()
	return true


# ------------------------------------------------------------------------ file


static func _load() -> void:
	var file := ConfigFile.new()
	# The first time there is none.
	file.load(FILE)
	for name: String in DEFAULTS:
		var value: Variant = file.get_value(name.get_slice("/", 0), name.get_slice("/", 1), DEFAULTS[name])
		_values[name] = value if typeof(value) == typeof(DEFAULTS[name]) else DEFAULTS[name]
	for action: String in KEYS:
		_keys[action] = file.get_value("keys", action, KEYS[action][1])


static func _save() -> void:
	var file := ConfigFile.new()
	for name: String in _values:
		file.set_value(name.get_slice("/", 0), name.get_slice("/", 1), _values[name])
	for action in _keys:
		if _keys[action] != KEYS[action][1]:
			file.set_value("keys", action, _keys[action])
	file.save(FILE)
