class_name KillFeed
extends VBoxContainer
## Who destroyed whom, and with what: the latest at the bottom, for a few seconds each.
## Also finds the words for the announcement of a kill.

const ROWS := 6
const SHOWN := 9.0
const FADE := 0.7
const GLIDE := 0.25
const NAME_WIDTH := 118.0
## Parts of the damage after the four abilities, see `rust/sim/src/stats.rs`.
const DRONES := 5
const ARMY := 6
## An announcement names the end of a streak from this length on.
const STREAK := 3
const NAMES := { "bastion": "Bastion", "army": "Army", "sanctuary": "Sanctuary" }


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)


func add(kill: Dictionary) -> void:
	if get_child_count() >= ROWS:
		_drop(get_child(0))
	var row := _row(kill)
	add_child(row)
	_slide(row, Vector2(56, 0))
	# It flares up, then it cools down.
	row.modulate = Color(2.4, 2.0, 1.5, 0.0)
	var tween := row.create_tween()
	tween.tween_property(row, "modulate:a", 1.0, 0.12)
	tween.tween_property(row, "modulate", Color.WHITE, 0.5)
	tween.tween_interval(SHOWN)
	tween.tween_property(row, "modulate:a", 0.0, FADE)
	tween.tween_callback(_drop.bind(row))


## The rows below it move up.
func _drop(row: Control) -> void:
	var height := row.get_combined_minimum_size().y + get_theme_constant("separation")
	for i in range(row.get_index() + 1, get_child_count()):
		_slide(get_child(i), Vector2(0, height))
	remove_child(row)
	row.queue_free()


## A row glides to its place from so far away, and from where it is now.
static func _slide(row: Control, way: Vector2) -> void:
	row.offset_transform_enabled = true
	row.offset_transform_visual_only = true
	row.offset_transform_position += way
	if row.has_meta("slide"):
		var last: Tween = row.get_meta("slide")
		last.kill()
	var tween := row.create_tween()
	tween.tween_property(row, "offset_transform_position", Vector2.ZERO, GLIDE).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	row.set_meta("slide", tween)


func _row(kill: Dictionary) -> Control:
	var is_mine: bool = _is_me(kill.slayer) or _is_me(kill.victim) or kill.helpers.any(_is_me)
	var panel := PanelContainer.new()
	panel.theme = Style.theme()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var box := Style.box(Color(Style.SOOT.lerp(_color(kill.slayer), 0.16), 0.92), Color(Style.WHITE_HEAT if is_mine else Style.BRASS, 0.95 if is_mine else 0.4), 2 if is_mine else 1, 6)
	box.corner_detail = 1
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", box)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 6)
	panel.add_child(line)
	line.add_child(_name(kill.slayer))
	line.add_child(Medal.create(kill.slayer, 32))
	for helper: Dictionary in kill.helpers:
		line.add_child(Medal.create(helper, 22))
	line.add_child(_weapon(kill))
	line.add_child(Medal.create(kill.victim, 32, true))
	line.add_child(_name(kill.victim))
	return panel


static func _name(who: Dictionary) -> Label:
	var text := name_of(who)
	var label := Style.name(text, 17, _color(who).lightened(0.45))
	label.add_theme_font_override("font", Style.BOLD_FONT)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# It clips, so it does not claim any width on its own.
	label.custom_minimum_size.x = minf(NAME_WIDTH, ceilf(Style.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 1.0)
	return label


## The symbol of the ability that did it.
static func _weapon(kill: Dictionary) -> SkillButton:
	var symbol := SkillButton.Symbol.ATTACK
	var accent := Style.EMBER
	if kill.slayer.kind == "commander":
		var about := Commanders.of(kill.slayer.commander)
		if kill.part < about.abilities.size() and kill.part >= 0:
			symbol = about.abilities[kill.part].symbol
			accent = about.abilities[kill.part].accent
		elif kill.part == DRONES:
			symbol = about.passive.symbol
			accent = about.charge_colors[1]
	var weapon := SkillButton.create(symbol, "", "", 30.0)
	if kill.part == ARMY:
		weapon = SkillButton.create_for(GameSim.BOT, "", "", 30.0)
	weapon.accent = accent
	weapon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return weapon


static func _is_me(who: Dictionary) -> bool:
	return who.side == GameSim.OWN and who.kind == "commander"


static func _color(who: Dictionary) -> Color:
	return WorldView.TEAM_COLORS[who.side]


## Bots are called like their commander.
static func name_of(who: Dictionary) -> String:
	if who.kind != "commander":
		return TranslationServer.translate(NAMES[who.kind])
	return Commanders.of(who.commander).name if who.is_bot else who.name


## Title, text, sound and color of the announcement. `rise` is how many seconds the player
## has to wait after the own death. `is_great` news are larger and stay longer.
func describe(kill: Dictionary, rise: int) -> Dictionary:
	var is_good: bool = kill.victim.side == GameSim.ENEMY
	var is_mine := _is_me(kill.slayer)
	var plain := _plain_title(kill)
	var news := {
		"title": plain,
		"text": "",
		"sound": "kill" if is_mine else "ally_kill" if is_good else "ally_fall",
		"color": Style.WHITE_HEAT if is_good else Style.EMBER,
		"pitch": 1.0,
		"is_great": false,
		"is_mine": is_mine or _is_me(kill.victim),
		"kill": kill,
	}
	if _is_me(kill.victim):
		# Late news can come after the return.
		if rise > 0:
			news.text = tr("You will rise in %d") % rise
		news.sound = "toll"
		return news
	var title := _great_title(kill, is_good, is_mine)
	if title != "":
		news.title = title
		news.text = plain
		news.is_great = true
		news.sound = "spree" if is_good else "doom"
		# Each kill of a combo sounds higher than the last one.
		news.pitch = pow(2.0, clampi(kill.combo - 1, 0, 4) * 2.0 / 12.0)
	return news


func _plain_title(kill: Dictionary) -> String:
	var is_me := _is_me(kill.victim)
	var victim := name_of(kill.victim)
	match kill.slayer.kind:
		"bastion":
			return tr("A bastion has slain you") if is_me else tr("A bastion has slain %s") % victim
		"army":
			return tr("The army has slain you") if is_me else tr("The army has slain %s") % victim
		"sanctuary":
			return tr("The sanctuary has burned you") if is_me else tr("The sanctuary has burned %s") % victim
	if is_me:
		return tr("%s has slain you") % name_of(kill.slayer)
	if _is_me(kill.slayer):
		return tr("You have slain %s") % victim
	return tr("%s has slain %s") % [name_of(kill.slayer), victim]


## The rarest thing about a kill, or nothing.
func _great_title(kill: Dictionary, is_good: bool, is_mine: bool) -> String:
	if kill.is_last:
		return tr("All enemies have fallen") if is_good else tr("All of us have fallen")
	match kill.combo:
		0, 1:
			pass
		2:
			return tr("Double kill")
		3:
			return tr("Triple kill")
		4:
			return tr("Fourfold kill")
		_:
			return tr("Fivefold kill")
	var slayer := name_of(kill.slayer)
	# From the tenth on, each kill counts.
	match mini(kill.streak, 10):
		3:
			return tr("You are on the hunt") if is_mine else tr("%s is on the hunt") % slayer
		5:
			return tr("You burn through them all") if is_mine else tr("%s burns through them all") % slayer
		7:
			return tr("Nobody stops you") if is_mine else tr("Nobody stops %s") % slayer
		10:
			return tr("All kneel before you") if is_mine else tr("All kneel before %s") % slayer
	if kill.ended >= STREAK:
		return tr("The hunt of %s is over") % name_of(kill.victim)
	if kill.is_first:
		return tr("The first saint has fallen")
	return ""
