class_name Chat
extends VBoxContainer
## What people write to each other during a match: the latest at the bottom, for some seconds
## each. While the player writes, all of them are visible. Each of the two channels can be off,
## see `is_on`.

signal written(is_team: bool, text: String)

const ROWS := 8
const FEW_ROWS := 4
const SHOWN := 12.0
const FADE := 0.7
const WIDTH := 420.0
## Of a line, and of the field below all lines.
const LINE := 24.0
const FIELD := 36.0

## How many lines there is space for.
var rows := ROWS

var _lines := VBoxContainer.new()
var _entry := HBoxContainer.new()
var _channel: Button
var _field := LineEdit.new()
var _is_team := true
## Whether the player may change the channel.
var _has_choice := false


## Whether the player wants to see and use this channel.
static func is_on(is_team: bool) -> bool:
	return Settings.read("display/team_chat" if is_team else "display/global_chat")


## How many lines fit in this height, together with the field.
static func rows_in(height: float) -> int:
	return clampi(floori((height - FIELD) / LINE), 1, ROWS)


func _init() -> void:
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", 2)
	add_child(_lines)
	add_child(_entry)
	_entry.hide()
	_channel = Style.button("", _switch)
	_channel.focus_mode = Control.FOCUS_NONE
	_channel.custom_minimum_size.x = 64
	_entry.add_child(_channel)
	_field.max_length = GameSim.CHAT_LENGTH
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.gui_input.connect(_press)
	_field.text_submitted.connect(_finish)
	_field.focus_exited.connect(_entry.hide)
	_entry.add_child(_field)


## Start to write. False if all channels that somebody could read are off.
func open(wants_all: bool, has_ally: bool) -> bool:
	var can_team := has_ally and is_on(true)
	var can_all := is_on(false)
	if not can_team and not can_all:
		return false
	_has_choice = can_team and can_all
	_channel.disabled = not _has_choice
	_field.placeholder_text = "Tab: change who can read it" if _has_choice else ""
	_choose(can_team and not (wants_all and can_all))
	_entry.show()
	_field.edit()
	return true


## Call this every frame, also while the match stands still.
func update(sim: GameSim) -> void:
	for line in sim.take_chat():
		if is_on(line.is_team):
			_add(line)
	var now := Time.get_ticks_msec() * 0.001
	var first := _lines.get_child_count() - rows
	for line: Line in _lines.get_children():
		line.visible = line.get_index() >= first and is_on(line.is_team)
		line.modulate.a = 1.0 if _entry.visible else clampf((line.ends - now) / FADE, 0.0, 1.0)


func _add(line: Dictionary) -> void:
	if _lines.get_child_count() >= ROWS:
		var oldest := _lines.get_child(0)
		_lines.remove_child(oldest)
		oldest.queue_free()
	_lines.add_child(Line.create(line))
	if line.side != GameSim.OWN:
		Sounds.play("click")


func _choose(is_team: bool) -> void:
	_is_team = is_team
	_channel.text = "Team" if is_team else "All"
	var color := channel_color(is_team)
	for state: String in ["font_color", "font_disabled_color"]:
		_channel.add_theme_color_override(state, color)


func _switch() -> void:
	if _has_choice:
		_choose(not _is_team)


static func channel_color(is_team: bool) -> Color:
	return WorldView.TEAM_COLORS[GameSim.OWN].lightened(0.45) if is_team else Style.WHITE_HEAT


func _press(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_ESCAPE:
		_field.clear()
		_field.release_focus()
	elif event.keycode == KEY_TAB:
		_switch()
	else:
		return
	get_viewport().set_input_as_handled()


func _finish(text: String) -> void:
	if text.strip_edges() != "":
		written.emit(_is_team, text)
	_field.clear()
	_field.release_focus()


## Keys that the field does not use, for example with Ctrl, must not become orders. The match
## still hears when a key is released, because the player can hold one from before.
func _shortcut_input(event: InputEvent) -> void:
	if _entry.visible and event is InputEventKey and event.pressed and event.keycode != KEY_F11:
		get_viewport().set_input_as_handled()


class Line extends RichTextLabel:
	var is_team := false
	## When it is gone, in seconds.
	var ends := 0.0


	## `about` is from `GameSim.take_chat`. People write the text, so it has no markup and no
	## translation.
	static func create(about: Dictionary) -> Line:
		var line := Line.new()
		line.is_team = about.is_team
		line.ends = Time.get_ticks_msec() * 0.001 + SHOWN
		line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.fit_content = true
		line.scroll_active = false
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_override("normal_font", Style.BOLD_FONT)
		line.add_theme_font_size_override("normal_font_size", 17)
		line.add_theme_color_override("default_color", Style.BONE)
		line.add_theme_color_override("font_outline_color", Style.SOOT)
		line.add_theme_constant_override("outline_size", 5)
		var channel := TranslationServer.translate("Team" if about.is_team else "All")
		line._add_part("[%s] " % channel, Chat.channel_color(about.is_team))
		line._add_part("%s: " % about.name, WorldView.TEAM_COLORS[about.side].lightened(0.45))
		line.add_text(about.text)
		return line


	func _add_part(part: String, color: Color) -> void:
		push_color(color)
		add_text(part)
		pop()
