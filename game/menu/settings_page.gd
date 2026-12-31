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
	["Improve an ability", "Ctrl + its key"],
	["Give the next order already", "Shift"],
	["Commander (twice: go there)", "1"],
	["Move the camera", "Arrows, middle mouse"],
	["Menu", "Esc"],
	["Fullscreen", "F11"],
]

var _tab := 0
var _tab_buttons: Array[Button] = []
var _scroll := ScrollContainer.new()
var _rows: VBoxContainer
## The action that waits for a new key.
var _waiting := ""
var _waiting_button: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var tabs := HBoxContainer.new()
	add_child(tabs)
	for i in TABS.size():
		var button := Style.button(TABS[i], open.bind(i))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(button)
		_tab_buttons.append(button)
	_scroll.custom_minimum_size = Vector2(560, 420)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var reset := Style.button("Reset this page", func() -> void:
		Settings.reset(SECTIONS[_tab])
		open(_tab)
	)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(reset)
	open(0)


func open(tab: int) -> void:
	_tab = tab
	_waiting = ""
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == tab)
	if _rows:
		_rows.queue_free()
		_scroll.remove_child(_rows)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	_scroll.scroll_vertical = 0
	match tab:
		0:
			_add_name()
			_add_choice("display/language", "Language", [""] + Language.NAMES.keys(), ["Like the system"] + Language.NAMES.values())
			_add_switch("display/story", "Story at the start", "Any key skips it.")
			_add_switch("display/fullscreen", "Fullscreen", "Also with F11.")
			_add_choice("display/render_scale", "Resolution", [0.5, 0.67, 0.8, 1.0, 1.5], ["50%", "67%", "80%", "100%", "150%"], "Of the 3D world. Lower is faster, higher is sharper.")
			_add_choice("display/antialiasing", "Smooth edges", [0, 1, 2, 3], ["Off", "2x", "4x", "8x"])
			_add_choice("display/shadows", "Shadows", [0, 1, 2], ["Off", "Simple", "Fine"])
			_add_choice("display/max_fps", "Frame rate", [0, 30, 60, 120, 144, 240], ["Unlimited", "30", "60", "120", "144", "240"])
			_add_switch("display/vsync", "VSync", "Prevents tearing, but adds a little delay.")
			_add_choice("display/ui_scale", "Size of the interface", [0.6, 0.7, 0.8, 0.9, 1.0, 1.15, 1.3, 1.5], ["60%", "70%", "80%", "90%", "100%", "115%", "130%", "150%"])
			_add_choice("display/cursor_size", "Size of the cursor", [1.0, 1.5, 2.0, 2.5, 3.0], ["Small", "Normal", "Large", "Very large", "Huge"])
			_add_switch("display/damage_numbers", "Show the damage of your commander")
			_add_switch("display/show_stats", "Show frame rate and network")
			_add_switch("online/discord", "Show in Discord what I play", "Your profile shows your commander and the size of the match.")
		1:
			_add_slider("sound/master", "Everything", 0.0, 1.0)
			_add_slider("sound/world", "Battle", 0.0, 1.0)
			_add_slider("sound/interface", "Interface and announcements", 0.0, 1.0)
			_add_slider("sound/voices", "Voices of the commanders", 0.0, 1.0)
			_add_slider("sound/music", "Music", 0.0, 1.0)
			_add_switch("sound/quiet_in_background", "Quiet in the background", "While another program is in front.")
		2:
			_add_switch("controls/hold_to_aim", "Hold to aim", "Hold an ability key to aim, release it to cast. Otherwise pressing it casts at once.")
			_add_switch("controls/auto_attack", "Attack without an order", "Your commander shoots at whoever comes close while it stands around. Otherwise only after a right-click on an enemy or an attack move.")
			_add_switch("controls/edge_pan", "Move the camera at the screen edge")
			_add_slider("controls/pan_speed", "Camera speed", 0.4, 2.0)
			_add_slider("controls/zoom_speed", "Zoom speed", 0.4, 2.0)
		KEYBINDINGS:
			_rows.add_child(Style.label("Click a key to change it.", 15, Color(Style.BONE, 0.65)))
			for action: String in Settings.KEYS:
				if action not in Settings.HIDDEN_KEYS:
					_add_key(action)
			_rows.add_child(Style.heading("Mouse and fixed keys"))
			for entry: Array in FIXED:
				var keys := Style.label(entry[1], 16, Style.WHITE_HEAT)
				keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_add_row(entry[0], keys)
		EXPERIMENTS:
			_rows.add_child(Style.label("These parts are not finished. They can change or go away.", 15, Color(Style.BONE, 0.65)))
			_add_switch("experiments/campaign", "Campaign", "Adds the campaign to the main menu. The first of three acts is ready to play.")


func _input(event: InputEvent) -> void:
	if _waiting == "" or not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.keycode != KEY_ESCAPE and not Settings.set_key(_waiting, event.physical_keycode):
		Sounds.play("deny")
		_waiting_button.text = "This key is taken"
		return
	_waiting = ""
	var position := _scroll.scroll_vertical
	# Another action may have a different key now as well.
	open(_tab)
	await get_tree().process_frame
	_scroll.scroll_vertical = position


func _add_row(text: String, control: Control, tip := "") -> void:
	var row := HBoxContainer.new()
	row.tooltip_text = tip
	var label := Style.label(text, 16)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	control.tooltip_text = tip
	control.custom_minimum_size = Vector2(190, 0)
	row.add_child(control)
	_rows.add_child(row)


func _add_name() -> void:
	var field := NamePrompt.field()
	field.text = Settings.read("player/name")
	field.text_changed.connect(func(text: String) -> void:
		if text.strip_edges() != "":
			Settings.write("player/name", text.strip_edges())
	)
	field.focus_exited.connect(func() -> void: field.text = Settings.read("player/name"))
	_add_row("Your name", field, "Other players see it from the next match on.")


func _add_switch(setting: String, text: String, tip := "") -> void:
	var is_on: bool = Settings.read(setting)
	var button := Style.button("On" if is_on else "Off", Callable())
	button.toggle_mode = true
	button.button_pressed = is_on
	button.toggled.connect(func(on: bool) -> void:
		button.text = "On" if on else "Off"
		Settings.write(setting, on)
	)
	_add_row(text, button, tip)


func _add_choice(setting: String, text: String, values: Array, names: Array, tip := "") -> void:
	var options := OptionButton.new()
	for i in values.size():
		options.add_item(names[i])
		var now: Variant = Settings.read(setting)
		if values[i] == now if now is String else is_equal_approx(values[i], now):
			options.select(i)
	options.item_selected.connect(func(i: int) -> void:
		Sounds.play("click")
		Settings.write(setting, values[i])
	)
	_add_row(text, options, tip)


func _add_slider(setting: String, text: String, low: float, high: float) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = Settings.read(setting)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void:
		Settings.write(setting, value)
		# To hear how loud it is now.
		if setting in ["sound/master", "sound/interface"]:
			Sounds.play("click")
		elif setting == "sound/world":
			Sounds.play_at("cannon", Vector3.ZERO)
		elif setting == "sound/voices" and not Sounds.is_speaking():
			Sounds.speak(SaintVoice.recording(Commanders.preferred(), "chosen", 0))
	)
	_add_row(text, slider)


func _add_key(action: String) -> void:
	var button := Style.button(Settings.key_label(action), Callable())
	button.pressed.connect(func() -> void:
		_waiting = action
		_waiting_button = button
		button.text = "Press a key"
	)
	_add_row(Settings.KEYS[action][0], button)
