class_name ArmyPanel
extends VBoxContainer
## What the player adds to every wave. A click adds a squad, a right-click takes one back. The
## metal goes away with each wave, as far as it reaches.

signal ordered(kind: int, count: int)

const COLUMNS := 4
const MOST := 9

var _grid := GridContainer.new()
var _cards: Dictionary[int, SkillButton] = {}
var _sum: Label


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	add_child(_grid)
	_sum = Style.label("", 15)
	add_child(_sum)


func update(sim: GameSim) -> void:
	var is_first := _cards.is_empty()
	var squads := sim.army()
	var kinds := squads.map(func(squad: Dictionary) -> int: return squad.kind)
	for kind: int in _cards.keys():
		if kind not in kinds:
			# The unit of an old specialization.
			_cards[kind].queue_free()
			_cards.erase(kind)
	for squad: Dictionary in squads:
		if squad.kind not in _cards:
			_add(squad)
			if not is_first:
				Motion.pulse(_cards[squad.kind], 0.3)
		var card := _cards[squad.kind]
		# One squad of the own unit comes for nothing.
		var total: int = squad.count + int(squad.is_own)
		card.caption = "×%d" % total if total > 0 else ""
		card.is_active = total > 0
		card.is_locked = not squad.is_open
		card.needed_level = 0 if squad.is_open or squad.is_own else squad.level
		card.set_meta("count", squad.count)
	var cost := sim.army_cost()
	var can_pay := cost <= sim.metal() + sim.income() * maxf(sim.next_wave(), 0.0)
	_sum.text = tr("Army: %d metal per wave") % roundi(cost) if can_pay else tr("Army: %d metal per wave. Too much: a part stays at home.") % roundi(cost)
	_sum.add_theme_color_override("font_color", Style.WHITE_HEAT if can_pay else Style.EMBER)


func _add(squad: Dictionary) -> void:
	var kind: int = squad.kind
	var card := SkillButton.create_for(kind, "", "", 62)
	card.accent = Style.WHITE_HEAT if squad.is_own else Hud.COOL
	card.price = roundi(squad.metal)
	card.tooltip_text = tr("%s\n\n%d in a squad, %d metal per wave.\nClick: one squad more. Right-click: one less.") % [tr(Hud.TIPS[kind]), squad.units, roundi(squad.metal)]
	if squad.is_own:
		card.tooltip_text += "\n" + tr("The first squad comes with every wave for nothing.")
	card.pressed.connect(func() -> void: _order(card, kind, 1))
	card.taken_back.connect(func() -> void: _order(card, kind, -1))
	_cards[kind] = card
	_grid.add_child(card)
	if squad.is_own:
		_grid.move_child(card, 0)


func _order(card: SkillButton, kind: int, change: int) -> void:
	if card.is_locked:
		return
	var count := clampi(int(card.get_meta("count", 0)) + change, 0, MOST)
	# Several fast clicks count before the server has answered.
	card.set_meta("count", count)
	ordered.emit(kind, count)
