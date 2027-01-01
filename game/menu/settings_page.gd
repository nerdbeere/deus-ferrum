class_name SettingsPage
extends VBoxContainer
## All settings, in tabs. Changes work at once.

const TABS := ["General", "Sound", "Controls", "Keybindings", "Experiments"]
const SECTIONS := ["display", "sound", "controls", "keys", "experiments"]
const KEYBINDINGS := 3
const EXPERIMENTS := 4
## What the mouse does, and keys that cannot be changed.
const FIXED := [
	["Move or attack", "Right-click"],
	["Attack-move", "Attack key, click"],
	["Give the next order already", "Shift"],
	["Write to all players", "Shift + chat key"],
	["Commander (twice: go there)", "1"],
	["Move the camera", "Arrows, middle mouse"],
	["Menu", "Esc"],
	["Fullscreen", "F11"],
]

## The heading above each key.
const KEY_GROUPS := ["Abilities", "Commander", "Specializations", "Camera", "Overview"]
const GROUP_OF_KEY := {
	"ability_1": "Abilities", "ability_2": "Abilities", "ability_3": "Abilities", "ability_4": "Abilities",
	"attack": "Commander", "stop": "Commander", "recall": "Commander",
	"item_1": "Specializations", "item_2": "Specializations", "item_3": "Specializations", "upgrade": "Specializations",
	"jump": "Camera", "follow": "Camera",
	"statistics": "Overview", "chat": "Overview", "help": "Overview",
}
const WIDTH := 620.0
const CONTROL_WIDTH := 200.0
const SHORTEST_LIST := 200.0
## At this height, no row of the first tab is cut in two.
const LONGEST_LIST := 518.0
## Everything around the list, and the space that stays free above and below the page.
const AROUND_LIST := 350.0

var _tab := 0
var _tab_buttons: Array[Button] = []
var _scroll := ScrollContainer.new()
var _content: MarginContainer
var _rows: VBoxContainer
## What the row under the mouse means.
var _tip := Style.label("", 15, Style.DIM)
var _key_buttons: Dictionary[String, Button] = {}
## The action that waits for a new key.
var _waiting := ""


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var tabs := HBoxContainer.new()
	add_child(tabs)
	for i in TABS.size():
		var button := Style.button(TABS[i], _change_tab.bind(i))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0, 36)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(button)
		_tab_buttons.append(button)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	# The rows have the same width on all tabs.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	add_child(_scroll)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	add_child(foot)
	var reset := Style.button("Reset this page", func() -> void:
		Settings.reset(SECTIONS[_tab])
		open(_tab)
		Motion.enter(_content, Vector2.ZERO)
	)
	reset.custom_minimum_size = Vector2(0, 36)
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(reset)
	_tip.custom_minimum_size = Vector2(0, 58)
	_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.add_theme_constant_override("line_spacing", 0)
	foot.add_child(_tip)
	get_viewport().size_changed.connect(_fit)
	visibility_changed.connect(_stop_waiting)
	# The panel around this page takes its smallest size from now. It grows later, but does not
	# get smaller than now. Thus the list starts short, for windows with little space.
	_scroll.custom_minimum_size = Vector2(WIDTH, SHORTEST_LIST)
	_fit.call_deferred()
	open(0)


## The list is as long as the window permits.
func _fit() -> void:
	_scroll.custom_minimum_size = Vector2(WIDTH, clampf(get_viewport_rect().size.y - AROUND_LIST, SHORTEST_LIST, LONGEST_LIST))


func _change_tab(tab: int) -> void:
	var from := Motion.FROM_LEFT if tab < _tab else Motion.FROM_RIGHT
	var is_other := tab != _tab
	open(tab)
	if is_other:
		Motion.enter(_content, from, 0.0, Motion.SHORT)


func open(tab: int) -> void:
	_tab = tab
	_waiting = ""
	_tip.text = ""
	_key_buttons.clear()
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == tab)
	if _content:
		_scroll.remove_child(_content)
		_content.queue_free()
	_content = MarginContainer.new()
	_content.add_theme_constant_override("margin_right", 12)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 0)
	_content.add_child(_rows)
	_scroll.scroll_vertical = 0
	match tab:
		0:
			_add_group("Player")
			_add_name()
			_add_choice("display/language", "Language", [""] + Language.NAMES.keys(), ["Like the system"] + Language.NAMES.values())
			_add_switch("display/story", "Story at the start", "Any key skips it.")
			_add_switch("online/discord", "Show in Discord what I play", "Your profile shows your commander and the size of the match.")
			_add_switch("online/share_performance", "Share performance data", "Our server saves how well your online matches run, and on which hardware. Without your name or IP address, for 90 days.")
			_add_group("Picture")
			_add_switch("display/fullscreen", "Fullscreen", "Also with F11.")
			_add_choice("display/render_scale", "Resolution", [0.5, 0.67, 0.8, 1.0, 1.5], ["50%", "67%", "80%", "100%", "150%"], "Of the 3D world. Lower is faster, higher is sharper.")
			_add_choice("display/antialiasing", "Smooth edges", [0, 1, 2, 3], ["Off", "2x", "4x", "8x"])
			_add_choice("display/shadows", "Shadows", [0, 1, 2], ["Off", "Simple", "Fine"])
			_add_choice("display/max_fps", "Frame rate", [0, 30, 60, 120, 144, 240], ["Unlimited", "30", "60", "120", "144", "240"])
			_add_switch("display/vsync", "VSync", "Prevents tearing, but adds a little delay.")
			_add_group("Interface and cursor")
			_add_choice("display/ui_scale", "Size of the interface", [0.6, 0.7, 0.8, 0.9, 1.0, 1.15, 1.3, 1.5], ["60%", "70%", "80%", "90%", "100%", "115%", "130%", "150%"])
			_add_choice("display/cursor_size", "Size of the cursor", [1.0, 1.5, 2.0, 2.5, 3.0], ["Small", "Normal", "Large", "Very large", "Huge"])
			_add_switch("display/damage_numbers", "Show the damage of your commander")
			_add_switch("display/wounds", "Show the damage that you take", "Red marks point at the attacker.")
			_add_switch("display/status_texts", "Show effects as text", "For example \"Stunned\" or \"Rooted\" above a commander.")
			_add_switch("display/show_stats", "Show frame rate and network")
			_add_group("Chat")
			_add_switch("display/team_chat", "Team chat", "Messages between you and your team. If this is off, you cannot read or write them.")
			_add_switch("display/global_chat", "Global chat", "Messages between all players of a match. If this is off, you cannot read or write them.")
		1:
			_add_group("Volume")
			_add_slider("sound/master", "Everything", 0.0, 1.0)
			_add_slider("sound/world", "Battle", 0.0, 1.0)
			_add_slider("sound/interface", "Interface and announcements", 0.0, 1.0)
			_add_slider("sound/voices", "Voices of the commanders", 0.0, 1.0)
			_add_slider("sound/music", "Music", 0.0, 1.0)
			_add_switch("sound/quiet_in_background", "Quiet in the background", "While another program is in front.")
		2:
			_add_group("Commander")
			_add_switch("controls/hold_to_aim", "Hold to aim", "Hold an ability key to aim, release it to cast. Otherwise pressing it casts at once.")
			_add_switch("controls/auto_attack", "Attack without an order", "Your commander shoots at whoever comes close while it stands around. Otherwise only after a right-click on an enemy or an attack move.")
			_add_group("Camera")
			_add_switch("controls/edge_pan", "Move the camera at the screen edge")
			_add_slider("controls/pan_speed", "Camera speed", 0.4, 2.0)
			_add_slider("controls/zoom_speed", "Zoom speed", 0.4, 2.0)
		KEYBINDINGS:
			_add_note("Click a key to change it.")
			var actions := Settings.KEYS.keys().filter(func(action: String) -> bool: return action not in Settings.HIDDEN_KEYS)
			for group: String in KEY_GROUPS:
				_add_group(group)
				for action: String in actions:
					if GROUP_OF_KEY[action] == group:
						_add_key(action)
			_add_group("Mouse and fixed keys")
			for entry: Array in FIXED:
				var keys := Style.label(entry[1], 16, Style.DIM)
				keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_add_row(entry[0], keys)
		EXPERIMENTS:
			_add_note("These parts are not finished. They can change or go away.")
			_add_switch("experiments/campaign", "Campaign", "Adds the campaign to the main menu. The first of three acts is ready to play.")


func _input(event: InputEvent) -> void:
	if _waiting == "" or not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	var button := _key_buttons[_waiting]
	if event.keycode != KEY_ESCAPE and not Settings.set_key(_waiting, event.physical_keycode):
		Sounds.play("deny")
		button.text = "This key is taken"
		Motion.refuse(button)
		return
	_stop_waiting()


## Another action may have a different key now as well.
func _stop_waiting() -> void:
	if _waiting == "":
		return
	_key_buttons[_waiting].set_pressed_no_signal(false)
	_waiting = ""
	for action in _key_buttons:
		var button := _key_buttons[action]
		var key := Settings.key_label(action)
		if button.text != key:
			button.text = key
			Motion.pulse(button, 0.06)


func _add_note(text: String) -> void:
	var note := Style.label(text, 16, Color(Style.BONE, 0.65))
	note.custom_minimum_size = Vector2(0, 32)
	_rows.add_child(note)


## A heading with a line that goes to the right edge.
func _add_group(text: String) -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 0 if _rows.get_child_count() == 0 else 16)
	margin.add_theme_constant_override("margin_bottom", 4)
	_rows.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	row.add_child(Style.heading(text))
	var line := ColorRect.new()
	line.color = Color(Style.BRASS, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)


func _add_row(text: String, control: Control, tip := "") -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.custom_minimum_size = Vector2(0, 38)
	var plain := _row_box(false)
	var bright := _row_box(true)
	panel.add_theme_stylebox_override("panel", plain)
	panel.mouse_entered.connect(func() -> void:
		panel.add_theme_stylebox_override("panel", bright)
		_tip.text = tip
	)
	panel.mouse_exited.connect(func() -> void:
		panel.add_theme_stylebox_override("panel", plain)
		_tip.text = ""
	)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var label := Style.label(text, 17)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	control.custom_minimum_size.x = CONTROL_WIDTH
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Thus the mouse is also on the row while it is on the control.
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(control)
	_rows.add_child(panel)
	return panel


static func _row_box(is_bright: bool) -> StyleBoxFlat:
	var box := Style.box(Color(Style.BONE, 0.07 if is_bright else 0.0), Style.BRASS, 0, 0)
	box.border_width_left = 2 if is_bright else 0
	box.content_margin_left = 12
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	return box


func _add_name() -> void:
	var field := NamePrompt.field()
	field.text = Settings.read("player/name")
	field.text_changed.connect(func(text: String) -> void:
		if text.strip_edges() != "":
			Settings.write("player/name", text.strip_edges())
	)
	field.focus_exited.connect(func() -> void: field.text = Settings.read("player/name"))
	_add_row("Your name", field, "Other players see it from the next match on.")


## A click anywhere in the row changes the switch.
func _add_switch(setting: String, text: String, tip := "") -> void:
	var button := ToggleSwitch.new()
	button.button_pressed = Settings.read(setting)
	button.text = _state(button.button_pressed)
	button.toggled.connect(func(on: bool) -> void:
		button.text = _state(on)
		Settings.write(setting, on)
	)
	var row := _add_row(text, button, tip)
	row.gui_input.connect(func(event: InputEvent) -> void:
		# The switch also passes on the clicks that it uses itself.
		var is_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if is_click and not button.is_hovered():
			Sounds.play("click")
			button.button_pressed = not button.button_pressed
	)


static func _state(is_on: bool) -> String:
	return "On" if is_on else "Off"


func _add_choice(setting: String, text: String, values: Array, names: Array, tip := "") -> void:
	var options := OptionButton.new()
	for i in values.size():
		options.add_item(names[i])
		var now: Variant = Settings.read(setting)
		if values[i] == now if now is String else is_equal_approx(values[i], now):
			options.select(i)
	Motion.press(options)
	options.item_selected.connect(func(i: int) -> void:
		Sounds.play("click")
		Motion.pulse(options, 0.05)
		Settings.write(setting, values[i])
	)
	_add_row(text, options, tip)


func _add_slider(setting: String, text: String, low: float, high: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = Settings.read(setting)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_filter = Control.MOUSE_FILTER_PASS
	# The wheel moves the page.
	slider.scrollable = false
	slider.add_theme_icon_override("grabber", _block(Style.BONE))
	slider.add_theme_icon_override("grabber_highlight", _block(Style.WHITE_HEAT))
	row.add_child(slider)
	var number := Style.label("%d%%" % roundi(slider.value * 100.0), 17, Style.WHITE_HEAT)
	number.custom_minimum_size = Vector2(44, 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		number.text = "%d%%" % roundi(value * 100.0)
		Settings.write(setting, value)
		# To hear how loud it is now.
		if setting in ["sound/master", "sound/interface"]:
			Sounds.play("click")
		elif setting == "sound/world":
			Sounds.play_at("cannon", Vector3.ZERO)
		elif setting == "sound/voices" and not Sounds.is_speaking():
			Sounds.speak(SaintVoice.recording(Commanders.preferred(), "chosen", 0))
	)
	_add_row(text, row)


## A piece of metal instead of the round handle of the engine.
static func _block(color: Color) -> Texture2D:
	var gradient := Gradient.new()
	gradient.colors = [color]
	gradient.offsets = [0.0]
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 9
	texture.height = 20
	return texture


## The button stays bright while it waits for the key.
func _add_key(action: String) -> void:
	var button := Style.button(Settings.key_label(action), Callable())
	button.toggle_mode = true
	button.pressed.connect(func() -> void:
		var is_waiting := _waiting == action
		_stop_waiting()
		if not is_waiting:
			_waiting = action
			button.set_pressed_no_signal(true)
			button.text = "Press a key"
	)
	_key_buttons[action] = button
	_add_row(Settings.KEYS[action][0], button)
