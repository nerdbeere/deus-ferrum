class_name Hud
extends CanvasLayer
## Everything on the screen during a match, except the world itself.

signal ability_clicked(ability: int)
signal attack_clicked
signal stop_clicked
signal build_menu_clicked
signal recall_clicked
signal upgrade_clicked
signal pause_clicked
## The player picks a specialization, or takes a choice of its tree.
signal specialization_picked(specialization: int)
signal choice_taken(fork: int, option: int)
## A unit to queue (or to take back, with a negative count), or a building to place.
signal item_clicked(kind: int, count: int)
signal factory_clicked(id: int)
signal repeat_clicked
signal leave_clicked
signal learn_clicked(ability: int)
signal minimap_clicked(place: Vector2)
signal minimap_ordered(place: Vector2)
signal end_clicked

const PRODUCTS: Array[int] = [GameSim.BOT, GameSim.ANTI_ARMOR, GameSim.TANK, GameSim.ARTILLERY, GameSim.COLOSSUS]
const STRUCTURES: Array[int] = [GameSim.FACTORY, GameSim.TURRET, GameSim.RADAR_TOWER, GameSim.REPAIR_PAD]
const TIPS := {
	GameSim.BOT: "Bot\nFast and cheap. Good in masses, bad against tanks.",
	GameSim.ANTI_ARMOR: "Anti-armor\nRockets against tanks, giants and commanders. Weak against bots.",
	GameSim.TANK: "Tank\nHolds the front line. Good against bots and turrets.",
	GameSim.ARTILLERY: "Artillery\nFires rockets at targets far away, but not at close ones.",
	GameSim.COLOSSUS: "Colossus\nThe heaviest guns and the thickest walls of the war.",
	GameSim.BREAKER: "Breaker\nA ram on wheels. Breaks buildings, and bastions hardly hurt it.",
	GameSim.WARDEN: "Warden\nA shrine that walks. Units around it take a third less damage and repair.",
	GameSim.FACTORY: "Factory\nProduces units. Has to be near your Core.",
	GameSim.TURRET: "Turret\nDefends the area around it.",
	GameSim.RADAR_TOWER: "Radar tower\nShows enemies far away as blips.",
	GameSim.REPAIR_PAD: "Repair pad\nRepairs allies around it.",
	GameSim.WASP: "Wasp\nAn aircraft. Flies over cliffs, and tanks and artillery cannot hit it.",
	GameSim.STOKER: "Stoker\nRuns into the enemy and bursts. Cheap, fast, and gone at once.",
	GameSim.CRUCIBLE: "Crucible\nIts shells leave burning ground behind.",
	GameSim.GHOUL: "Ghoul\nEats wrecks: that repairs it, and the metal goes to your whole team.",
	GameSim.GRAVEDIGGER: "Gravedigger\nRaises the last of the fallen around it, again and again.",
	GameSim.STALKER: "Stalker\nNobody sees it until it strikes. Its first hit does three times the damage.",
	GameSim.FALCON: "Falcon\nAn aircraft with a long gun. Hunts commanders and giants.",
	GameSim.CHERUB: "Cherub\nA small aircraft without a weapon. It stays behind tanks and repairs whoever needs it most.",
	GameSim.TEMPLAR: "Templar\nVery tough. Allies close to it take less damage.",
	GameSim.COIL: "Coil\nEach of its bolts jumps to two more enemies.",
	GameSim.THUNDERHEAD: "Thunderhead\nA slow storm above the crowd. Hurts and slows many at once.",
	GameSim.BOMBARD: "Bombard\nReaches further than any bastion. Helpless when someone is close.",
	GameSim.SAPPER: "Sapper\nTears buildings down. Bastions hardly hurt it.",
	GameSim.HATCHERY: "Hatchery\nBuilds a new bot every few seconds while it marches.",
	GameSim.WEAVER: "Weaver\nIts shots hold the victim where it stands.",
	GameSim.SMITH: "Smith\nA heavy walker. Its hammer stuns everyone it hits.",
	GameSim.GRAPNEL: "Grapnel\nAims a chain at the heaviest enemy, then pulls it out of its line.",
	GameSim.SOWER: "Sower\nLeaves mines behind that burst under the enemy.",
	GameSim.SERAPH: "Seraph\nAn aircraft that drops heavy bombs on whoever is below.",
	GameSim.ZEPHYR: "Zephyr\nA very fast skiff. Its bolts stun for a moment.",
	GameSim.RAMPART: "Rampart\nCarries a dome that stops enemy shots.",
	GameSim.LEECH: "Leech\nDrinks from its victims and feeds everyone around it.",
}
## What the next level of a building brings.
const UPGRADES := {
	GameSim.FACTORY: "Produces 35% faster",
	GameSim.TURRET: "40% more damage",
	GameSim.RADAR_TOWER: "Reaches 30% further",
	GameSim.REPAIR_PAD: "Repairs 50% faster",
}
const FIRE := Color(1.0, 0.52, 0.14)
const COOL := Color(0.35, 0.62, 1.0)
const GREEN := Color(0.35, 0.80, 0.45)
const DARK := Color(0.04, 0.04, 0.05)
## The wave timer gets hot in the last seconds.
const WAVE_WARNING := 5
## No time of a wave is on the screen yet.
const UNKNOWN := -100
## Metal that comes or goes at once and is worth a note, and how long the note stays.
const GREAT_CHANGE := 10.0
const CHANGE_SHOWN := 1.2

var _status: Label
var _army: Label
var _title: Label
var _crest: TextureRect
var _crest_tween: Tween
var _metal: Label
## What the number shows. It follows the real metal.
var _metal_shown := -1.0
var _metal_before := 0.0
## How much came or went at once.
var _change: Label
var _change_left := 0.0
var _goal: Label
var _passive_name := ""
var _health: Control
var _health_trail := Trail.new()
## What the bar shows: health, shield, full health and trail.
var _health_drawn := Vector4.ZERO
var _charge: PassiveBar
var _commander_plate: Plate
var _was_alive := true
## Seconds until the commander is back, on its crest.
var _rise: Label
var _level: Label
var _level_shown := 0
var _recall: SkillButton
var _return: Control
var _return_share := 0.0
var _return_left := 0.0
var _statistics := Statistics.new()
var _experience: Control
var _experience_share := 0.0
var _learn: Array[LearnTab] = []
var _abilities: Array[SkillButton] = []
var _advice: Label
var _advice_plate: PanelContainer
## All buttons that have a key.
var _buttons: Array[SkillButton] = []
## Names below buttons.
var _titles: Dictionary[SkillButton, Label] = {}
var _attack: SkillButton
var _build: SkillButton
var _items: Dictionary[int, SkillButton] = {}
var _product_row: HBoxContainer
var _structure_row: BoxContainer
var _building_panel: HBoxContainer
var _building_text: Label
var _upgrade: SkillButton
var _shown_building := -1
var _factory_row: HBoxContainer
var _factories: Array = []
var _selected := -1
var _factories_label: Label
var _repeat: Button
var _income: Label
var _clock: Label
var _wave: Label
## Seconds, or less than 0 while the waves of a round fight.
var _wave_left := UNKNOWN
var _top_plate: Plate
var _core_bars: Array[CoreBar] = []
var _bank: Button
var _message: Label
var _message_left := 0.0
var _names: Array[Label] = []
var _menu: Overlay
## Only in Lanes matches.
var _tree: TechTree
var _pause := PauseSign.new()
var _result: Overlay
var _minimap: Minimap
var _minimap_plate: Plate
var _command_plate: Plate
var _dread := ColorRect.new()
var _dread_share := 0.0
var _dread_beat := 0.0
var _hunters := 0
## What the edges of the screen show of it, see `Wounds`.
var _pain := 0.0
var _announcer := Announcer.new()
var _kill_feed := KillFeed.new()
var _numbers := DamageNumbers.new()
var _wounds := Wounds.new()
var _signs := StatusSigns.new()
var _countdown := Countdown.new()
var _chat := Chat.new()
var _voice := SaintVoice.create(24)
## Only in the campaign.
var _director: Director
var _saint: CoreBar
var _commander: Dictionary
var _is_host := false
var _has_factories := false
var _has_works := false
var _drag_box: Panel
var _wait := 0.0
var _health_share := 1.0
var _shield_share := 0.0
var _charge_share := 0.0
var _is_hot := false
var _full_health := 1.0


func _ready() -> void:
	# The edges of the screen turn red while a bastion shoots at the commander.
	var fear := ShaderMaterial.new()
	fear.shader = preload("res://game/hud/dread.gdshader")
	_dread.material = fear
	_dread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dread.hide()
	add_child(_dread)
	_dread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drag_box = Panel.new()
	_drag_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_box.add_theme_stylebox_override("panel", Style.box(Color(0.45, 1, 0.5, 0.12), Color(0.45, 1, 0.5, 0.9), 1, 0))
	_drag_box.hide()
	add_child(_drag_box)
	_status = _label(13)
	_status.position = Vector2(12, 8)
	add_child(_status)


## Call this once, as soon as the match is known.
func build(sim: GameSim, is_host: bool) -> void:
	_is_host = is_host
	_has_factories = sim.has_factories()
	_has_works = sim.has_works()
	if sim.mission() >= 0:
		_director = Director.create(sim)
	_commander = Commanders.of(sim.commander_kind())
	_add_top_bar(sim)
	_add_commander_panel(sim)
	_add_command_panel(sim)
	_add_minimap(sim)
	add_child(_announcer)
	add_child(_numbers)
	add_child(_wounds)
	add_child(_signs)
	# Below all panels.
	for part: Control in [_numbers, _wounds, _signs]:
		move_child(part, 0)
	add_child(_countdown)
	_announcer.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_announcer.offset_top = 142
	add_child(_kill_feed)
	_kill_feed.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	_kill_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_message = _label(20)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.hide()
	add_child(_message)
	# One above the other over the plate of the commander: advice, message, return, voice.
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 264)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_return = _bar(20, _draw_return)
	_return.custom_minimum_size.x = 280
	add_child(_return)
	_return.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 296)
	_return.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_return.hide()
	add_child(_voice)
	_voice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 322)
	_voice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_chat)
	_chat.written.connect(sim.write)
	_chat.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 10)
	_chat.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# In the campaign, there is no lobby to go back to.
	_menu = Overlay.create_menu(is_host and not _director)
	_add_overlay(_menu)
	_menu.closed.connect(toggle_menu)
	_menu.paused.connect(func() -> void:
		toggle_menu()
		pause_clicked.emit()
	)
	_menu.hide()
	# The player can change the keys there.
	_menu.visibility_changed.connect(_write_texts)
	add_child(_statistics)
	_statistics.hide()
	if _has_works:
		_tree = TechTree.create(sim.commander_kind())
		_tree.picked.connect(specialization_picked.emit)
		_tree.chosen.connect(choice_taken.emit)
		add_child(_tree)
	_pause.resumed.connect(pause_clicked.emit)
	add_child(_pause)
	if _director:
		add_child(_director)
		_director.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
		_director.grow_vertical = Control.GROW_DIRECTION_BOTH
	_buttons.assign(find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is SkillButton and node.action != ""))
	_write_texts()
	_arrive()


## The plates come in from their edges, once, while the curtain goes up.
func _arrive() -> void:
	var plates: Dictionary[Plate, Vector2] = {
		_top_plate: Motion.FROM_ABOVE, _minimap_plate: Motion.FROM_LEFT,
		_commander_plate: Motion.FROM_BELOW, _command_plate: Motion.FROM_RIGHT,
	}
	for plate in plates:
		plate.modulate.a = 0.0
	# The first pictures are slow, and nobody sees them.
	for i in 4:
		await get_tree().process_frame
	var delay := 0.25
	for plate in plates:
		Motion.enter(plate, plates[plate] * 1.6, delay)
		delay += Motion.STEP


## A key moves its button like a click.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.is_echo():
		return
	var action := Settings.action_of(event)
	for button in _buttons:
		if button.action != action or not button.is_visible_in_tree():
			continue
		var ability := _abilities.find(button)
		if ability >= 0 and _learn[ability].visible and (event.ctrl_pressed or button.is_locked):
			# This is where the player can learn it.
			Motion.pulse(_learn[ability], 0.3)
		elif ability < 0 or not event.ctrl_pressed:
			button.push()


## Texts that are put together do not follow a new language on their own.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_write_texts()
		for bar in _core_bars:
			bar.queue_redraw()


func _write_texts() -> void:
	if not _commander:
		return
	_passive_name = tr(_commander.get("charge", _commander.passive.tip)).get_slice("\n", 0).get_slice(" (", 0)
	_charge.queue_redraw()
	if _has_works:
		_level.text = tr("Level %d") % _level_shown
		_advice.text = "Choose your first ability" if _abilities.all(func(button: SkillButton) -> bool: return button.is_locked) else "Learn or improve an ability"
	_wave_left = UNKNOWN
	for button in _buttons:
		button.queue_redraw()
	for kind in _items:
		var more := ""
		if kind in PRODUCTS:
			more = tr("Shift: 5, %s: 20. Right-click takes back.") % ("Cmd" if OS.get_name() == "macOS" else tr("Ctrl"))
		elif kind != GameSim.FACTORY:
			more = tr("The commander walks there if it is too far away.")
		_items[kind].tooltip_text = (tr(TIPS[kind]) + "\n\n" + more).strip_edges()
	for button in _titles:
		_titles[button].text = tr(button.tooltip_text).get_slice("\n", 0).get_slice(" (", 0)


func update(sim: GameSim, selection: PackedInt32Array, aiming: int, attack_armed: bool, placing: int, delta: float) -> void:
	_update_dread(sim, delta)
	_update_health(sim, delta)
	var is_alive := sim.commander() >= 0
	if is_alive != _was_alive:
		_was_alive = is_alive
		_rise.visible = not is_alive
		# Burnt out until the commander is back.
		if is_alive:
			_light_crest(Color(2.6, 2.1, 1.5))
		else:
			_light_crest(Color(1.8, 0.8, 0.5))
	if not is_alive:
		_rise.text = str(ceili(sim.respawn_seconds()))
	for i in _abilities.size():
		var button := _abilities[i]
		button.seconds_left = sim.cooldown(i)
		button.cooldown = sim.cooldown(i) / sim.full_cooldown(i)
		button.is_active = aiming == i
		button.is_disabled = not is_alive
		if _has_works:
			button.rank = sim.rank(i)
			button.max_rank = sim.max_rank(i)
			button.is_learnable = sim.can_learn(i)
			if button.is_locked != (button.rank == 0):
				button.is_locked = button.rank == 0
				_write_texts()
			var level := sim.learn_level(i)
			button.needed_level = level if button.is_locked and level > sim.commander_level() else 0
			button.caption = tr("Again") if sim.has_second_use(i) else ""
	if _has_works:
		_update_learning()
		_update_level(sim)
	_pause.update(sim)
	_chat.update(sim)
	_place_chat()
	if _tree:
		_tree.update(sim)
	_attack.is_active = attack_armed
	_build.is_active = _structure_row.visible
	var was_returning := _return_left > 0.0
	_return_left = sim.recall_left()
	if _return_left > 0.0:
		_return_share = 1.0 - _return_left / sim.recall_seconds()
		_return.queue_redraw()
		if not was_returning:
			Motion.enter(_return, Motion.FROM_BELOW * 0.5, 0.0, Motion.SHORT)
	elif was_returning:
		Motion.leave(_return)
	if _recall:
		_recall.is_active = _return_left > 0.0
		_recall.is_disabled = not is_alive
	if _statistics.visible:
		_statistics.display(sim)
	_minimap.update(sim, delta)
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			Motion.leave(_message)
	_update_metal(sim.metal(), delta)
	_selected = -1
	if not selection.is_empty() and sim.unit_kind(selection[0]) == GameSim.FACTORY:
		_selected = selection[0]
	_update_building(sim, selection)
	if _has_factories:
		_factories = sim.factories()
		_update_factories()
	for kind in _items:
		var button := _items[kind]
		var is_structure := kind in STRUCTURES
		button.is_active = is_structure and placing == kind
		if is_structure:
			button.is_disabled = sim.metal() < sim.cost(kind) or kind != GameSim.FACTORY and not is_alive
			button.caption = str(roundi(sim.cost(kind)))
		else:
			button.is_disabled = _factories.is_empty()
	for side in _core_bars.size():
		var open := 0 if sim.is_core_guarded(side) else ceili(sim.guard_return(side))
		_core_bars[side].follow(sim.core_health(side), open, sim.bastions(side), delta)
	if _saint:
		var health := sim.saint_health()
		# It keeps its place, so that the plate does not move when the saint comes.
		_saint.modulate.a = 1.0 if health > 0.0 else 0.0
		_saint.follow(health, -1, 0, delta)
	if sim.result() != 0 and not _result:
		_show_result(sim)

	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.1
	_income.text = tr("+%d per second") % roundi(sim.income())
	if _goal and not _result:
		_update_goal()
	var seconds := int(sim.seconds())
	@warning_ignore("integer_division")
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	if _wave:
		_update_wave(ceili(sim.next_wave()), sim.round())
	if _bank:
		_update_bank(sim)
	_title.text = _commander.title if is_alive else tr("Back in %d") % ceili(sim.respawn_seconds())
	_status.visible = Settings.read("display/show_stats")
	var ping := sim.ping_milliseconds()
	_status.text = tr("%d FPS\nserver %s ms\nping %s ms\nbuffer %.0f ms\nstalls %d, longest %d ms") % [
		Engine.get_frames_per_second(), Language.decimal(sim.step_milliseconds()), "–" if ping < 0 else str(ping),
		sim.delay_milliseconds(), sim.stalls(), sim.longest_stall_milliseconds(),
	]
	_army.visible = not _has_works and sim.mission_waves() == 0
	_army.text = tr("%d in your army") % sim.army_size() if selection.size() < 2 else tr("%d in your army   %d selected") % [sim.army_size(), selection.size()]


## Above each ability that a point can be spent on, there is a tab. The name makes room for them.
func _update_learning() -> void:
	var count := 0
	for i in _learn.size():
		var is_offered := _abilities[i].is_learnable
		if is_offered and not _learn[i].visible:
			Motion.enter(_learn[i], Motion.FROM_ABOVE * 0.7, count * Motion.STEP, Motion.SHORT)
		elif not is_offered:
			_learn[i].hide()
		count += int(is_offered)
	if (count > 0) == _advice_plate.visible:
		return
	_advice_plate.visible = count > 0
	_tree.lift(40.0 if count > 0 else 0.0)
	if count > 0:
		_title.hide()
		Motion.enter(_advice_plate, Motion.FROM_BELOW * 0.5, 0.0, Motion.SHORT)
	else:
		Motion.enter(_title, Vector2.ZERO)


## A bastion shoots at the commander, or something hurts it: the edges turn red, and beat once for each new one.
func _update_dread(sim: GameSim, delta: float) -> void:
	var hunters := sim.hunters()
	if hunters > _hunters:
		_dread_beat = 1.0
	_hunters = hunters
	var share := move_toward(_dread_share, 0.45 + 0.55 * sim.dread() if hunters > 0 else 0.0, delta * 3.0)
	if share == _dread_share and _dread_beat == 0.0 and _wounds.pain == _pain:
		return
	_dread_share = share
	_dread_beat = move_toward(_dread_beat, 0.0, delta * 1.6)
	_pain = _wounds.pain
	_dread.visible = share > 0.0 or _pain > 0.0
	_dread.material.set_shader_parameter("strength", maxf(share, _pain))
	_dread.material.set_shader_parameter("beat", maxf(_dread_beat, _pain * 0.6))


func _update_health(sim: GameSim, delta: float) -> void:
	_health_share = sim.commander_health()
	_shield_share = sim.shield()
	_full_health = sim.full_health()
	_health_trail.follow(_health_share, delta)
	var health := Vector4(_health_share, _shield_share, _full_health, _health_trail.share)
	if health != _health_drawn:
		_health_drawn = health
		_health.queue_redraw()
	var charge := sim.charge()
	var is_hot := sim.is_melting_down()
	# While it is hot, it flickers.
	if charge != _charge_share or is_hot != _is_hot or is_hot:
		_charge_share = charge
		_is_hot = is_hot
		_charge.queue_redraw()


func _light_crest(from: Color) -> void:
	if _crest_tween:
		_crest_tween.kill()
	_crest.self_modulate = from
	_crest_tween = create_tween()
	_crest_tween.tween_property(_crest, "self_modulate", Color.WHITE if _was_alive else Color(0.28, 0.26, 0.28), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _update_level(sim: GameSim) -> void:
	var level := sim.commander_level()
	if level != _level_shown:
		if _level_shown > 0:
			Motion.pulse(_level, 0.5)
			_light_crest(Color(2.6, 2.1, 1.5))
			_commander_plate.flare(Style.WHITE_HEAT)
		_level_shown = level
		_level.text = tr("Level %d") % level
	if sim.experience() != _experience_share:
		_experience_share = sim.experience()
		_experience.queue_redraw()


## The number runs after the real metal, so that one sees where it goes. It never lies for long.
func _update_metal(metal: float, delta: float) -> void:
	if _metal_shown < 0.0:
		_metal_shown = metal
		_metal_before = metal
		_metal.text = "%d" % metal
	var change := metal - _metal_before
	_metal_before = metal
	if absf(change) >= GREAT_CHANGE:
		_change.text = "%+d" % roundi(change)
		_change.add_theme_color_override("font_color", Style.WHITE_HEAT if change > 0.0 else Style.EMBER)
		_change_left = CHANGE_SHOWN
		Motion.enter(_change, Motion.FROM_BELOW * 0.5, 0.0, Motion.SHORT)
		Motion.pulse(_metal)
	elif _change_left > 0.0:
		_change_left -= delta
		if _change_left <= 0.0:
			Motion.leave(_change, Motion.FROM_ABOVE * 0.5)
	if _metal_shown == metal:
		return
	var before := int(_metal_shown)
	_metal_shown = move_toward(_metal_shown, metal, delta * maxf(absf(metal - _metal_shown) * 9.0, 20.0))
	if int(_metal_shown) != before:
		_metal.text = "%d" % _metal_shown


## `rounds` is how many have begun, or -1 in a match without rounds.
func _update_wave(left: int, rounds: int) -> void:
	if left == _wave_left or left < 0 and rounds < 0:
		return
	var is_near := left >= 0 and left <= WAVE_WARNING
	if is_near != (_wave_left <= WAVE_WARNING) or _wave_left < 0 or left < 0:
		_wave.add_theme_color_override("font_color", Style.WHITE_HEAT if is_near else Style.BONE)
	if is_near and _wave_left > 0:
		Motion.pulse(_wave, 0.16)
	_wave_left = left
	if rounds < 0:
		_wave.text = tr("Wave in %d s") % left
	elif left < 0:
		_wave.text = tr("Round %d") % rounds
	else:
		_wave.text = tr("Round %d in %d s") % [rounds + 1, left]


## What to do now, in one sentence.
func _update_goal() -> void:
	var goal := "Break through on a lane, then destroy both bastions at the enemy Core."
	var color := Style.BONE
	if _director:
		goal = _director.goal()
	elif _core_bars[1].open != 0:
		goal = "Destroy the enemy Core!"
		color = Style.WHITE_HEAT
	elif _core_bars[0].open != 0:
		goal = "Protect your Core!"
		color = Style.EMBER
	if goal == _goal.text:
		return
	if _goal.text != "":
		Motion.enter(_goal, Motion.FROM_BELOW * 0.5)
		_top_plate.flare(Style.WHITE_HEAT)
	_goal.text = goal
	_goal.add_theme_color_override("font_color", color)


## A short hint for the player.
func say(text: String, sound := "deny") -> void:
	Sounds.play(sound)
	_message.text = text
	_message_left = 2.0
	Motion.enter(_message, Motion.FROM_BELOW * 0.5, 0.0, Motion.SHORT)


## Names above the other commanders.
func show_names(names: Array, camera: Camera3D) -> void:
	while _names.size() < names.size():
		var label := _label(14)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(160, 20)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		add_child(label)
		move_child(label, 0)
		_names.append(label)
	for i in _names.size():
		var label := _names[i]
		label.visible = i < names.size() and not camera.is_position_behind(names[i].position)
		if label.visible:
			label.text = "%s  %d" % [names[i].name, names[i].level] if _has_works and names[i].has("level") else names[i].name
			label.modulate = names[i].get("color", WorldView.TEAM_COLORS[names[i].get("shade", names[i].side)].lightened(0.45))
			var top: Vector3 = names[i].position + Vector3(0, names[i].get("height", 8.4), 0)
			label.position = camera.unproject_position(top) - Vector2(80, 18)


## News for the player, with a sound.
## What moves with each picture: the numbers of the damage, and the countdown.
func show_moment(sim: GameSim, alpha: float, camera: Camera3D, delta: float) -> void:
	_numbers.update(camera, delta)
	if sim.commander() >= 0:
		_wounds.update(camera, sim.unit_position(sim.commander(), alpha), delta)
	_signs.update(sim.conditions(alpha) if Settings.read("display/status_texts") else [], camera, delta)
	_countdown.update(sim.countdown())


func show_wounds(wounds: PackedFloat32Array) -> void:
	if not wounds.is_empty():
		_wounds.add(wounds, _full_health)


func show_hits(hits: PackedFloat32Array) -> void:
	_numbers.add(hits)


func announce(title: String, text: String, sound: String, color := Style.BONE) -> void:
	_announcer.announce(title, text, sound, color)


## A commander or a bastion fell.
func report_kill(sim: GameSim, kill: Dictionary) -> void:
	_kill_feed.add(kill)
	# The match itself says what the loss of a bastion means.
	if kill.victim.kind == "commander" and sim.result() == 0:
		_announcer.announce_kill(_kill_feed.describe(kill, ceili(sim.respawn_seconds())))


## A line of the player's own commander. In the campaign, the story has its own lines for
## the great moments.
func speak(sim: GameSim, moment: String, delay := 0.0) -> void:
	# In the campaign, nobody shouts into a conversation.
	if is_instance_valid(_director) and (moment not in SaintVoice.POLITE or _director.is_talking()):
		return
	create_tween().tween_callback(_voice.say.bind(sim.commander_kind(), moment)).set_delay(delay)


## Something happens there that the player should look at.
func alarm(place: Vector2) -> void:
	_minimap.alarm(place)
	_minimap_plate.flare(Style.EMBER)


## Corners of the ground that the camera sees.
func show_view(corners: PackedVector2Array) -> void:
	_minimap.view = corners


## Use a unit or building of the visible panel, by its number.
func use_item(index: int) -> void:
	var row := _structure_row if _structure_row.visible else _product_row
	if row.visible and index < row.get_child_count():
		var place := row.get_child(index)
		var button: SkillButton = place if place is SkillButton else place.get_child(0)
		button.pressed.emit()


## Write to the own team, or to everybody. `others` is how many people are here besides the
## player, and `allies` is how many of them are in the own team.
func open_chat(wants_all: bool, allies: int, others: int) -> void:
	if _menu.visible:
		return
	if others == 0:
		say("No other person is in this match")
	elif not _chat.open(wants_all, allies > 0):
		say("This chat is off in the settings")
	elif _tree and _tree.is_open():
		# It would cover the text.
		_tree.toggle()


func toggle_tree() -> void:
	_tree.toggle()


## Take one of the cards. False if the player has nothing to choose.
func take_choice(option: int) -> bool:
	return _tree != null and _tree.take(option)


func toggle_menu() -> void:
	if _result:
		# The match is over: there is only the result to go back to.
		_result.show()
	else:
		_menu.close_settings()
		_menu.visible = not _menu.visible


## Escape was pressed. True if that closed something.
func go_back() -> bool:
	# Only the panel. The cards stay, or the player could never choose again.
	if _tree and _tree.is_open():
		_tree.toggle()
		return true
	for overlay in [_result, _menu]:
		if overlay and overlay.visible:
			overlay.go_back()
			return true
	return false


## For the selected factory, or for all of them.
func toggle_repeat(sim: GameSim) -> void:
	var are_repeating := not _factories.is_empty()
	for factory in _factories:
		if _selected < 0 or factory.id == _selected:
			are_repeating = are_repeating and factory.repeat
	sim.set_repeat(_selected, not are_repeating)


## The list of all keys; the same key closes it again.
func toggle_help() -> void:
	if _menu.visible:
		toggle_menu()
		return
	toggle_menu()
	_menu.show_keybindings()


func show_build_menu(shown: bool) -> void:
	if _has_works:
		return
	_structure_row.visible = shown
	_product_row.visible = _has_factories and not shown
	_factories_label.visible = not shown and _has_factories


func is_build_menu_open() -> bool:
	return _structure_row.visible


func show_drag_box(rect: Rect2) -> void:
	_drag_box.show()
	_drag_box.position = rect.position
	_drag_box.size = rect.size


func hide_drag_box() -> void:
	_drag_box.hide()


func _add_commander_panel(sim: GameSim) -> void:
	_commander_plate = _panel(Control.PRESET_CENTER_BOTTOM)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 18)
	_commander_plate.add_child(sides)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 5)
	sides.add_child(left)
	_crest = TextureRect.new()
	_crest.texture = _commander.crest
	_crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest.custom_minimum_size = Vector2(96, 0)
	_crest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_crest)
	_rise = _label(48)
	_rise.add_theme_font_override("font", Style.BOLD_FONT)
	_rise.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rise.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rise.hide()
	_crest.add_child(_rise)
	_rise.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _has_works:
		_level = _label(18)
		_level.add_theme_font_override("font", Style.BOLD_FONT)
		_level.add_theme_color_override("font_color", Style.WHITE_HEAT)
		_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left.add_child(_level)
		_experience = _bar(8, _draw_experience)
		_experience.mouse_filter = Control.MOUSE_FILTER_STOP
		_experience.tooltip_text = "Experience\nEnemies that die near one of your commanders fill this bar. Your whole\nteam always has the same level."
		left.add_child(_experience)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	sides.add_child(column)
	# The name, or the tabs to learn an ability.
	var lane := Control.new()
	lane.custom_minimum_size.y = 32
	lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(lane)
	_title = Style.title("", 28)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lane.add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for i: int in _commander.abilities.size():
		var ability: Dictionary = _commander.abilities[i]
		var button := SkillButton.create(ability.symbol, "ability_%d" % (i + 1), ability.tip)
		button.accent = ability.accent
		# There is nothing else to do with an ability that waits to be learned.
		button.pressed.connect(func() -> void:
			if button.is_locked and button.is_learnable:
				learn_clicked.emit(i)
			else:
				ability_clicked.emit(i)
		)
		button.facts = sim.ability_facts.bind(i)
		button.note = func() -> String:
			var level := sim.learn_level(i)
			if not button.is_learnable:
				if not _has_works or level == 0 or sim.commander_level() >= sim.max_level():
					return ""
				return tr("From level %d") % level if level > sim.commander_level() else tr("You get a point with the next level")
			var key := Settings.key_label(button.action)
			return tr("Learn: Ctrl + %s") % key if button.is_locked else tr("Improve: Ctrl + %s") % key
		_abilities.append(button)
		var learn := LearnTab.create(button)
		learn.pressed.connect(learn_clicked.emit.bind(i))
		button.add_child(learn)
		_learn.append(learn)
		row.add_child(_named(button, 90))

	_health = _bar(24, _draw_health)
	column.add_child(_health)
	_charge = PassiveBar.new()
	_charge.facts = sim.passive_facts
	_charge.custom_minimum_size.y = 18
	_charge.draw.connect(_draw_charge)
	_charge.tooltip_text = _commander.passive.tip
	column.add_child(_charge)
	if _has_works:
		_add_advice()


func _add_advice() -> void:
	_advice = _label(18)
	_advice.add_theme_font_override("font", Style.BOLD_FONT)
	_advice.add_theme_color_override("font_color", Style.WHITE_HEAT)
	_advice_plate = PanelContainer.new()
	_advice_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := Style.panel(4)
	back.content_margin_left = 16
	back.content_margin_right = 16
	_advice_plate.add_theme_stylebox_override("panel", back)
	_advice_plate.add_child(_advice)
	_advice_plate.hide()
	add_child(_advice_plate)
	_advice_plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 228)
	_advice_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_advice_plate.grow_vertical = Control.GROW_DIRECTION_BEGIN


## A button with its name below, which is the first line of its tooltip.
func _named(button: SkillButton, width: float) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	var name_ := _label(14)
	name_.custom_minimum_size.x = width
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(name_)
	_titles[button] = name_
	return column


func _add_top_bar(sim: GameSim) -> void:
	_top_plate = _panel(Control.PRESET_CENTER_TOP)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_top_plate.add_child(column)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	if sim.has_cores():
		# In a defense, the enemy has no Core.
		for side in 2 if sim.mission_waves() == 0 else 1:
			var bar := CoreBar.create(side, ["Your Core", "Enemy Core"][side], _has_works)
			_core_bars.append(bar)
			if _has_works:
				bar.tooltip_text = "The two bastions at a Core protect it. When both have fallen, the Core is open\nuntil one of them returns. Whoever destroys the enemy Core wins."
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", -2)
	middle.custom_minimum_size.x = 96
	_clock = _label(28)
	_clock.add_theme_font_override("font", Style.BOLD_FONT)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_clock)
	if sim.next_wave() >= 0.0 or sim.round() >= 0:
		_wave = _label(16)
		_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		middle.add_child(_wave)
	if not _core_bars.is_empty():
		row.add_child(_core_bars[0])
	row.add_child(middle)
	if _core_bars.size() > 1:
		row.add_child(_core_bars[1])
	elif _director:
		# The saint that a defense ends with.
		_saint = CoreBar.create(1, "Brood", false)
		row.add_child(_saint)
	if _has_works or _director:
		column.add_child(_divider())
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		column.add_child(line)
		line.add_child(Style.heading("Goal"))
		_goal = _label(17)
		line.add_child(_goal)
	if _has_factories:
		_bank = Style.button("", _press_bank.bind(sim))
		_bank.focus_mode = Control.FOCUS_NONE
		_bank.custom_minimum_size = Vector2(178, 0)
		_bank.tooltip_text = "Core upgrade\nMore metal per second for everyone in the team. The bank pays for it:\na quarter of all reclaimed metal goes there."
		row.add_child(_bank)


func _press_bank(sim: GameSim) -> void:
	if sim.upgrade_seconds() > 0.0:
		sim.cancel_upgrade()
	else:
		sim.upgrade_core()


func _update_bank(sim: GameSim) -> void:
	var cost := sim.upgrade_cost()
	if sim.upgrade_seconds() > 0.0:
		_bank.text = tr("Upgrading, cancel (%s)  %d") % [Settings.key_label("upgrade"), ceili(sim.upgrade_seconds())]
		_bank.disabled = false
	elif cost < 0.0:
		_bank.text = "Core at highest level"
		_bank.disabled = true
	else:
		_bank.text = tr("Core %d   bank %d / %d (%s)") % [sim.core_level(), sim.bank(), cost, Settings.key_label("upgrade")]
		_bank.disabled = sim.bank() < cost


static func _draw_centered(on: Control, text: String, at: Vector2, width: float, size_: int) -> void:
	on.draw_string_outline(Style.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size_, 5, Color(0, 0, 0, 0.85))
	on.draw_string(Style.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size_, Color.WHITE)


func _add_command_panel(sim: GameSim) -> void:
	_command_plate = _panel(Control.PRESET_BOTTOM_RIGHT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_command_plate.add_child(column)

	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 8)
	purse.tooltip_text = tr("Metal\nYou get it all the time, and from wrecks within %d m of your commander:\nthe circle on the ground shows how far it reaches. Your team shares it.") % roundi(sim.own_reclaim_radius())
	if _has_works:
		purse.tooltip_text += "\n" + tr("It turns into more units with every wave, by itself: first those of\nyour specialization, then the strongest that your metal is enough for.")
	column.add_child(purse)
	var ingot := Control.new()
	ingot.custom_minimum_size = Vector2(36, 28)
	ingot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ingot.draw.connect(func() -> void: SkillButton.draw_ingot(ingot, Vector2(16, 16), 1.05, Style.WHITE_HEAT))
	purse.add_child(ingot)
	_metal = _label(30)
	_metal.add_theme_font_override("font", Style.BOLD_FONT)
	_metal.add_theme_color_override("font_color", Style.WHITE_HEAT)
	purse.add_child(_metal)
	_change = _label(18)
	_change.add_theme_font_override("font", Style.BOLD_FONT)
	_change.hide()
	purse.add_child(_change)
	_income = _label(16)
	_income.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_income.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	purse.add_child(_income)
	# In a defense, nothing stands between the metal and the commands.
	if sim.mission_waves() == 0 and not _has_works:
		column.add_child(_divider())
	if _has_works:
		column.add_child(Style.label("Strengthens your next wave", 15, Style.DIM))
		column.add_child(_divider())
		var tree := Style.button("Specializations", toggle_tree)
		tree.focus_mode = Control.FOCUS_NONE
		column.add_child(tree)

	_army = _label(14)
	column.add_child(_army)
	_factories_label = _label(14)
	_factories_label.visible = _has_factories
	column.add_child(_factories_label)
	_factory_row = HBoxContainer.new()
	column.add_child(_factory_row)
	_product_row = HBoxContainer.new()
	_product_row.visible = _has_factories
	column.add_child(_product_row)
	for i in PRODUCTS.size():
		_add_item(_product_row, PRODUCTS[i], i)
	_structure_row = BoxContainer.new()
	column.add_child(_structure_row)
	var structures := STRUCTURES if _has_factories else STRUCTURES.slice(1)
	structures = structures.filter(func(kind: int) -> bool: return sim.is_allowed(kind))
	for i in structures.size():
		_add_item(_structure_row, structures[i], i)
	_structure_row.hide()
	_building_panel = HBoxContainer.new()
	column.add_child(_building_panel)
	_upgrade = SkillButton.create(SkillButton.Symbol.UPGRADE, "upgrade", "Upgrade this building. It is out of service until that is done.", 48)
	_upgrade.accent = GREEN
	_upgrade.pressed.connect(upgrade_clicked.emit)
	_building_panel.add_child(_upgrade)
	_building_text = _label(14)
	_building_panel.add_child(_building_text)
	_building_panel.hide()
	column.add_child(_divider())

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	_attack = SkillButton.create(SkillButton.Symbol.ATTACK, "attack", "Attack\nClick: attack the enemy closest to the cursor, or go there and fight on the way.\nDrag a circle: attack everything inside that area.", 48)
	_attack.accent = COOL
	_attack.pressed.connect(attack_clicked.emit)
	row.add_child(_named(_attack, 84))
	var stop := SkillButton.create(SkillButton.Symbol.STOP, "stop", "Stop", 48)
	stop.accent = COOL
	stop.pressed.connect(stop_clicked.emit)
	row.add_child(_named(stop, 84))
	if sim.has_cores():
		_recall = SkillButton.create(SkillButton.Symbol.RECALL, "recall", "Return\nStand still for 6 seconds, and your commander is back at the fountain\nbehind your Core, where it recovers quickly. Moving, fighting and\ndamage interrupt it.", 48)
		_recall.accent = COOL
		_recall.pressed.connect(recall_clicked.emit)
		row.add_child(_named(_recall, 84))
	_build = SkillButton.create(SkillButton.Symbol.BUILD, "build", "Build", 48)
	_build.accent = GREEN
	_build.pressed.connect(build_menu_clicked.emit)
	var build_ := _named(_build, 84)
	build_.visible = not _has_works
	row.add_child(build_)
	if _has_factories:
		_repeat = Style.button("", repeat_clicked.emit)
		_repeat.toggle_mode = true
		_repeat.focus_mode = Control.FOCUS_NONE
		_repeat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_repeat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_repeat.tooltip_text = "Finished units go back into the queue."
		row.add_child(_repeat)


func _add_item(row: Container, kind: int, index: int) -> void:
	var action := "item_%d" % (index + 1)
	var button := SkillButton.create_for(kind, action, "", 48)
	button.accent = GREEN if kind in STRUCTURES else COOL
	button.pressed.connect(func() -> void: item_clicked.emit(kind, _count()))
	button.taken_back.connect(func() -> void:
		if kind not in STRUCTURES:
			item_clicked.emit(kind, -_count())
	)
	_items[kind] = button
	row.add_child(_named(button, 74))


static func _count() -> int:
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
		return 20
	return 5 if Input.is_key_pressed(KEY_SHIFT) else 1


## The menu of the selected building: its level, and what the next one brings.
func _update_building(sim: GameSim, selection: PackedInt32Array) -> void:
	var id := selection[0] if not selection.is_empty() else -1
	var building := sim.building(id) if id >= 0 else {}
	var is_core := id >= 0 and sim.unit_kind(id) == GameSim.CORE
	_building_panel.visible = not _has_works and (is_core or not building.is_empty())
	if not _building_panel.visible:
		_shown_building = -1
		return
	var level: int = sim.core_level() if is_core else building.level
	var price: float = sim.upgrade_cost() if is_core else building.price
	var title := tr("Core") if is_core else tr(TIPS[building.kind]).get_slice("\n", 0)
	var effect := tr("More metal for the whole team,\npaid by the bank") if is_core else tr(UPGRADES[building.kind])
	if not is_core:
		effect = tr("%s,\n40%% more health") % effect
	_upgrade.rank = 0 if is_core else level
	_upgrade.max_rank = 0 if is_core or building.max_level > 3 else building.max_level
	_upgrade.cooldown = 0.0 if is_core else 1.0 - building.built
	if is_core and sim.upgrade_seconds() > 0.0:
		effect = tr("Upgrading. Click again to cancel: %d") % ceili(sim.upgrade_seconds())
	elif not is_core and building.built < 1.0:
		effect = tr("Under construction")
	elif price < 0.0:
		effect = tr("Highest level")
	_upgrade.is_disabled = price < 0.0 or price > (sim.bank() if is_core else sim.metal())
	_upgrade.caption = str(roundi(price)) if price >= 0.0 else ""
	_building_text.text = tr("%s, level %d\n%s") % [title, level, effect]
	if id != _shown_building:
		_shown_building = id
		_upgrade.calm()


## One small button per factory: what it makes, how far, and how much is waiting.
func _update_factories() -> void:
	_factories_label.text = tr("No factory yet: press %s") % Settings.key_label("build") if _factories.is_empty() else ("This factory" if _selected >= 0 else "All factories")
	while _factory_row.get_child_count() < _factories.size():
		var button := SkillButton.create_for(GameSim.FACTORY, "", "Select this factory. Right-click on the ground then sets where its units go.", 40)
		var index := _factory_row.get_child_count()
		button.accent = COOL
		button.pressed.connect(func() -> void: factory_clicked.emit(_factories[index].id))
		_factory_row.add_child(button)
	var waiting := {}
	var are_repeating := not _factories.is_empty()
	for i in _factory_row.get_child_count():
		var button: SkillButton = _factory_row.get_child(i)
		button.visible = i < _factories.size()
		if not button.visible:
			continue
		var factory: Dictionary = _factories[i]
		var queue: PackedInt32Array = factory.queue
		var total := 0
		var is_chosen: bool = _selected < 0 or factory.id == _selected
		for k in range(0, queue.size(), 2):
			total += queue[k + 1]
			if is_chosen:
				waiting[queue[k]] = waiting.get(queue[k], 0) + queue[k + 1]
		button.picture = queue[0] if total > 0 else GameSim.FACTORY
		button.cooldown = 1.0 - factory.progress if total > 0 else 0.0
		button.caption = str(total) if total > 0 else ""
		button.is_active = factory.id == _selected
		if is_chosen:
			are_repeating = are_repeating and factory.repeat
	_repeat.set_pressed_no_signal(are_repeating)
	_repeat.text = tr("Repeat (%s)") % Settings.key_label("repeat")
	for kind in PRODUCTS:
		_items[kind].caption = str(waiting[kind]) if waiting.has(kind) else ""


## The table of what everyone did, as long as its key is held.
func show_statistics(shown: bool) -> void:
	if _result:
		return
	_statistics.visible = shown
	if shown:
		_statistics.move_to_front()


func _show_result(sim: GameSim) -> void:
	_menu.hide()
	Statistics.write_log(sim)
	@warning_ignore("integer_division")
	var time := "%d:%02d" % [int(sim.seconds()) / 60, int(sim.seconds()) % 60]
	var has_won := sim.result() > 0
	if _director:
		_show_mission_result(sim.mission(), has_won)
		return
	var facts := [["Time", time]]
	if sim.has_cores():
		facts.append_array(Statistics.own_facts(sim))
	_result = Overlay.create_result(_is_host, has_won, facts, _statistics if sim.has_cores() else null)
	_add_overlay(_result)
	# The result hides the interface, but people still have something to say.
	var front := CanvasLayer.new()
	front.layer = layer + 2
	add_child(front)
	_chat.reparent(front, false)
	_result.closed.connect(_result.hide)
	Sounds.play("victory" if has_won else "defeat")
	Sounds.music("hymn")
	# Below the entries of the result.
	_voice.reparent(_result)
	_voice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 10)
	speak(sim, "win" if has_won else "lose", 1.8)


## Above everything that stands in its column: the minimap, and with a large interface also the
## commander. The cards of a choice come and go. The result has none of them, but a table that
## needs the space.
func _place_chat() -> void:
	var height := get_viewport().get_visible_rect().size.y
	var bottom := height - 10.0
	_chat.rows = Chat.FEW_ROWS
	if not _result or not _result.visible:
		for part: Control in [_minimap_plate, _commander_plate, _tree.offer() if _tree else null]:
			if part and part.visible and part.position.x < _chat.position.x + Chat.WIDTH:
				bottom = minf(bottom, part.position.y - 12.0)
		_chat.rows = Chat.rows_in(bottom - _top_plate.get_rect().end.y)
	if _chat.offset_bottom != bottom - height:
		_chat.offset_bottom = bottom - height
		_chat.offset_top = _chat.offset_bottom


func _show_mission_result(mission: int, has_won: bool) -> void:
	_director.queue_free()
	if has_won:
		Campaign.win(mission, _director.living())
		Campaign.next = ["outro", mission]
		_result = Overlay.create_mission_result(true, "The ember is yours", tr("Lastlight burns for %d more nights.") % Campaign.nights())
	else:
		Campaign.lose()
		_result = Overlay.create_mission_result(false, "The Core is broken", tr("This defeat cost one night. Nights left: %d") % Campaign.nights())
		Sounds.speak(Campaign.voice("lost_1"))
	_add_overlay(_result)
	_result.retried.connect(func() -> void:
		Campaign.next = ["retry", mission]
		leave_clicked.emit()
	)
	Sounds.play("victory" if has_won else "defeat")
	Sounds.music("hymn")


## The host can leave during the match. Then another person can end it for all.
func set_host(is_host: bool) -> void:
	if is_host == _is_host:
		return
	_is_host = is_host
	if not _director:
		_menu.set_host(is_host)
		if _result:
			_result.set_host(is_host)


## Call this after every tick.
func watch() -> void:
	if is_instance_valid(_director):
		_director.watch()


func _add_overlay(overlay: Overlay) -> void:
	if overlay == _result:
		overlay.replace(self)
	else:
		add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.ended.connect(end_clicked.emit)
	overlay.left.connect(leave_clicked.emit)


func _add_minimap(sim: GameSim) -> void:
	_minimap_plate = _panel(Control.PRESET_BOTTOM_LEFT)
	_minimap = Minimap.create(sim)
	_minimap.looked_at.connect(minimap_clicked.emit)
	_minimap.ordered.connect(minimap_ordered.emit)
	_minimap_plate.add_child(_minimap)


func _panel(corner: Control.LayoutPreset) -> Plate:
	var panel := Plate.create()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 10)
	panel.grow_vertical = Control.GROW_DIRECTION_END if corner == Control.PRESET_CENTER_TOP else Control.GROW_DIRECTION_BEGIN
	match corner:
		Control.PRESET_BOTTOM_RIGHT:
			panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_BOTTOM_LEFT:
			panel.grow_horizontal = Control.GROW_DIRECTION_END
		_:
			panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	return panel


static func _label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Style.TEXT_FONT)
	label.add_theme_color_override("font_color", Style.BONE)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 4)
	# Opaque, because the outlines of neighboring letters overlap.
	label.add_theme_color_override("font_outline_color", Style.SOOT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Between two groups of a plate.
static func _divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(Style.BRASS, 0.3)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _bar(height: float, draw: Callable) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, height)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(draw)
	return bar


func _draw_health() -> void:
	var size := _health.size
	_health.draw_rect(Rect2(Vector2.ZERO, size), DARK)
	# When health and shield do not fit, both get narrower.
	var total := maxf(1.0, _health_share + _shield_share)
	var health := size.x * _health_share / total
	var shield := size.x * _shield_share / total
	var color := GREEN if _health_share > 0.35 else Color(0.95, 0.35, 0.2)
	var lost := minf(size.x * (_health_trail.share - _health_share) / total, size.x - health - shield)
	_health.draw_rect(Rect2(health + shield, 0, lost, size.y), Trail.COLOR)
	_health.draw_rect(Rect2(0, 0, health, size.y), color)
	_health.draw_rect(Rect2(0, 0, health, size.y * 0.4), color.lightened(0.18))
	_health.draw_rect(Rect2(health, 0, shield, size.y), Color(0.82, 0.86, 0.96))
	_health.draw_rect(Rect2(health, 0, shield, size.y * 0.4), Color(0.95, 0.97, 1.0))
	# One notch per 1,000.
	var notches := floori(_full_health * total / 1000.0)
	for i in range(1, notches + 1):
		var x := size.x * i * 1000.0 / (_full_health * total)
		_health.draw_line(Vector2(x, 0), Vector2(x, size.y * 0.4), Color(0, 0, 0, 0.5), 1.0)
	var text := "%d / %d" % [roundi(_health_share * _full_health), roundi(_full_health)]
	if _shield_share > 0.0:
		text += "   +%d" % roundi(_shield_share * _full_health)
	_health.draw_rect(Rect2(Vector2.ZERO, size), Color(Style.BRASS, 0.7), false)
	_draw_centered(_health, text, Vector2(0, size.y - 6), size.x, 17)


func _draw_return() -> void:
	var size := _return.size
	_return.draw_rect(Rect2(Vector2.ZERO, size), Color(DARK, 0.9))
	_return.draw_rect(Rect2(0, 0, size.x * _return_share, size.y), COOL.darkened(0.2))
	_return.draw_rect(Rect2(Vector2.ZERO, size), Color(Style.BRASS, 0.7), false)
	_draw_centered(_return, tr("Returning  %s") % Language.decimal(_return_left), Vector2(0, size.y - 4), size.x, 15)


func _draw_experience() -> void:
	var area := Rect2(Vector2.ZERO, _experience.size)
	_experience.draw_rect(area, DARK)
	_experience.draw_rect(Rect2(0, 0, area.size.x * _experience_share, area.size.y), Style.WHITE_HEAT)
	_experience.draw_rect(area, Color(Style.BRASS, 0.7), false)


## The name on the left, and how much of it there is on the right.
func _draw_charge() -> void:
	var size := _charge.size
	_charge.draw_rect(Rect2(Vector2.ZERO, size), DARK)
	var color: Color = _commander.charge_colors[0].lerp(_commander.charge_colors[1], _charge_share)
	if _is_hot:
		color = Color(1.0, 0.85, 0.5).lerp(FIRE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02))
	_charge.draw_rect(Rect2(0, 0, size.x * _charge_share, size.y), color.darkened(0.25))
	for i in range(1, 4):
		var x := size.x * i / 4.0
		_charge.draw_line(Vector2(x, 0), Vector2(x, size.y), Color(Style.BONE, 0.12), 1.0)
	_charge.draw_rect(Rect2(Vector2.ZERO, size), Color(Style.BRASS, 0.5), false)
	var ink := Style.DIM.lerp(Color.WHITE, minf(_charge_share * 4.0, 1.0))
	for part: Array in [[_passive_name, HORIZONTAL_ALIGNMENT_LEFT], ["%d%%" % roundi(_charge_share * 100.0), HORIZONTAL_ALIGNMENT_RIGHT]]:
		_charge.draw_string_outline(Style.BOLD_FONT, Vector2(7, size.y - 4), part[0], part[1], size.x - 14, 14, 4, Style.SOOT)
		_charge.draw_string(Style.BOLD_FONT, Vector2(7, size.y - 4), part[0], part[1], size.x - 14, 14, ink)


## The end of a bar that stays for a moment after a loss, and then catches up.
class Trail:
	const COLOR := Color(1.0, 0.86, 0.68)
	const WAIT := 0.35

	var share := 0.0
	var _wait := 0.0

	func follow(target: float, delta: float) -> void:
		if share <= target:
			share = target
			_wait = WAIT
			return
		_wait -= delta
		if _wait <= 0.0:
			share = maxf(target, share - delta * (0.06 + (share - target) * 5.0))


## Name and state of a Core, its health, and the bastions that still stand. The two are
## mirrored around the clock.
class CoreBar extends Control:
	const HEIGHT := 18.0
	const TOP := 21.0
	const BREAK := 0.9
	const FLASH := 1.0

	## 0 while it is protected, otherwise the seconds until it is again, or -1 if it stays open.
	var open := -1

	var _side := 0
	var _title := ""
	var _has_state := false
	var _health := 1.0
	var _trail := Trail.new()
	var _bastions := 0
	## As many as there were at the start.
	var _all_bastions := 0
	## Before the last change, and how far that change is shown, from 0 to 1.
	var _bastions_before := 0
	var _break := 1.0
	## Light on the state after a change, from 1 to 0.
	var _flash := 0.0
	var _tween: Tween


	static func create(side: int, title: String, has_state: bool) -> CoreBar:
		var bar := CoreBar.new()
		bar._side = side
		bar._title = title
		bar._has_state = has_state
		bar.custom_minimum_size = Vector2(248, 60 if has_state else 40)
		return bar


	func follow(health: float, open_: int, bastions: int, delta: float) -> void:
		var trail := _trail.share
		_trail.follow(health, delta)
		if health == _health and open == open_ and bastions == _bastions and trail == _trail.share:
			return
		_health = health
		# At the first time, nothing has changed yet.
		if _all_bastions > 0:
			if bastions != _bastions:
				_bastions_before = _bastions
				create_tween().tween_method(_show_break, 0.0, 1.0, BREAK)
			if (open == 0) != (open_ == 0):
				if _tween:
					_tween.kill()
				_tween = create_tween()
				_tween.tween_method(_show_flash, 1.0, 0.0, FLASH)
		_bastions = bastions
		_all_bastions = maxi(_all_bastions, bastions)
		open = open_
		queue_redraw()


	func _show_break(value: float) -> void:
		_break = value
		queue_redraw()


	func _show_flash(value: float) -> void:
		_flash = value
		queue_redraw()


	func _draw() -> void:
		var width := size.x
		var color := WorldView.TEAM_COLORS[_side]
		var near := HORIZONTAL_ALIGNMENT_LEFT if _side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		draw_string(Style.BOLD_FONT, Vector2(0, 15), tr(_title), near, width, 18, color.lightened(0.45))
		var is_protected := open == 0
		if is_protected or _has_state:
			var far := HORIZONTAL_ALIGNMENT_RIGHT if _side == 0 else HORIZONTAL_ALIGNMENT_LEFT
			var state := tr("Protected") if is_protected else tr("Open") if open < 0 else tr("Open for %d s") % open
			draw_string(Style.TEXT_FONT if is_protected else Style.BOLD_FONT, Vector2(0, 15), state, far, width, 16, (Style.BONE if is_protected else Style.EMBER).lerp(Color.WHITE, _flash))

		var back := Rect2(0, TOP, width, HEIGHT)
		draw_rect(back, Style.SOOT)
		# Both shrink towards the clock.
		for part: Array in [[_trail.share, Trail.COLOR], [_health, color.darkened(0.2)]]:
			var filled: float = width * part[0]
			draw_rect(Rect2(width - filled if _side == 0 else 0.0, TOP, filled, HEIGHT), part[1])
		# A frame of light while it is protected.
		draw_rect(back, Style.BONE if is_protected else Color(Style.BRASS, 0.7), false, 2.0 if is_protected else 1.0)
		if _flash > 0.0:
			draw_rect(back.grow(5.0 * (1.0 - _flash)), Color(Style.WHITE_HEAT, _flash), false, 3.0)
		Hud._draw_centered(self, "%d%%" % ceili(_health * 100.0), Vector2(0, TOP + 14), width, 15)

		if _all_bastions == 0:
			return
		var text_width := Style.TEXT_FONT.get_string_size(tr("Bastions"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(Style.TEXT_FONT, Vector2(0, 57), tr("Bastions"), near, width, 15, Color(Style.BONE, 0.85))
		for i in _all_bastions:
			var x := text_width + 16.0 + i * 20.0
			_draw_mask(i, Vector2(x if _side == 0 else width - x, 51), color.lightened(0.1))


	## The mask with its horns. A bastion that falls breaks in the middle.
	func _draw_mask(i: int, at: Vector2, color: Color) -> void:
		var half: PackedVector2Array = [Vector2(0, -3), Vector2(3, -3), Vector2(8, -7), Vector2(6, 3), Vector2(0, 8)]
		var whole := half.duplicate()
		for k in [3, 2, 1]:
			whole.append(half[k] * Vector2(-1, 1))
		if i < _bastions:
			# One that has returned is still hot.
			var heat := 1.0 - _break if i >= _bastions_before else 0.0
			draw_set_transform(at, 0.0, Vector2.ONE * (1.0 + 0.5 * heat))
			draw_colored_polygon(whole, color.lerp(Style.WHITE_HEAT, heat))
			draw_circle(Vector2(0, 0.5), 2.0, Style.WHITE_HEAT)
		else:
			whole.append(whole[0])
			draw_set_transform(at)
			draw_polyline(whole, Color(Style.BONE, 0.35), 1.0)
			if i < _bastions_before and _break < 1.0:
				for way: float in [-1.0, 1.0]:
					draw_set_transform(at + Vector2(way * 9.0 * _break, 16.0 * _break * _break), way * _break, Vector2(way, 1) * (1.0 + 0.4 * (1.0 - _break)))
					draw_colored_polygon(half, Color(Style.WHITE_HEAT.lerp(color, minf(_break * 2.0, 1.0)), 1.0 - _break * _break))
		draw_set_transform(Vector2.ZERO)


## Stands above its ability and points to it, so that one still sees what one learns.
class LearnTab extends Button:
	var _ability: SkillButton

	static func create(ability: SkillButton) -> LearnTab:
		var tab := LearnTab.new()
		tab._ability = ability
		tab.text = "+"
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_font_size_override("font_size", 24)
		for state: String in ["normal", "hover", "pressed"]:
			var box := Style.box(Color("4a230d") if state == "normal" else Style.EMBER, Style.EMBER if state == "normal" else Style.WHITE_HEAT, 2, 4)
			box.corner_detail = 1
			tab.add_theme_stylebox_override(state, box)
		tab.add_theme_color_override("font_color", Style.WHITE_HEAT)
		tab.add_theme_color_override("font_hover_color", Style.SOOT)
		tab.position = Vector2(0, -37)
		tab.size = Vector2(64, 28)
		tab.tooltip_text = ability.tooltip_text
		tab.hide()
		return tab

	func _draw() -> void:
		draw_colored_polygon([Vector2(25, 28), Vector2(39, 28), Vector2(32, 34)], Style.EMBER)

	func _make_custom_tooltip(text: String) -> Object:
		return _ability._make_custom_tooltip(text)


## The charge of the passive ability. Its tooltip has the values.
class PassiveBar extends Control:
	var facts := Callable()

	func _make_custom_tooltip(text: String) -> Object:
		return FactTip.create(tr(text), facts.call())
