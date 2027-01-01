class_name ArmyPanel
extends VBoxContainer
## What the player adds to every wave, and whether the metal reaches for it. A click adds a
## squad, a right-click takes one back.

signal ordered(kind: int, count: int)

const COLUMNS := 4
const MOST := 9

var _bar := WaveBar.new()
var _state := Style.label("", 16)
var _grid := GridContainer.new()
var _cards: Dictionary[int, SkillButton] = {}


func _init() -> void:
	add_theme_constant_override("separation", 6)
	add_child(_bar)
	_state.add_theme_font_override("font", Style.BOLD_FONT)
	add_child(_state)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	add_child(_grid)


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
	_show_payment(squads, sim.metal(), sim.income(), maxf(sim.next_wave(), 0.0))


func _show_payment(squads: Array, metal: float, income: float, seconds: float) -> void:
	var prices := _prices(squads)
	var cost := 0.0
	for price in prices:
		cost += price
	var now := _pay(prices, metal)
	# The metal often reaches exactly, and then the last digit must not decide.
	var later := _pay(prices, metal + income * seconds + 0.1)
	var paid := PackedFloat32Array()
	var waiting := PackedFloat32Array()
	var left_out := PackedFloat32Array()
	for i in prices.size():
		(left_out if not later[i] else paid if now[i] else waiting).append(prices[i])
	_bar.follow(metal, cost, paid, waiting, left_out)
	var is_short := not left_out.is_empty()
	if prices.is_empty():
		_state.text = tr("No squads to pay for")
	elif is_short:
		_state.text = tr("%d of %d squads stay at home") % [left_out.size(), prices.size()]
	elif waiting.is_empty():
		_state.text = tr("Paid. %d metal left") % floori(metal - cost)
	else:
		_state.text = tr("Paid in %d s") % ceili((cost - metal) / income)
	_state.add_theme_color_override("font_color", Style.EMBER if is_short else Style.BONE if prices.is_empty() else Style.WHITE_HEAT)


## The price of each squad, in the order in which a wave pays for them: one of each kind, then
## the second one of each. See `raise_army` in `army.rs`.
static func _prices(squads: Array) -> PackedFloat32Array:
	var prices := PackedFloat32Array()
	for turn in MOST:
		for squad: Dictionary in squads:
			if turn < squad.count:
				prices.append(squad.metal)
	return prices


## Which squads the metal reaches for. One that is too expensive does not stop the next one.
static func _pay(prices: PackedFloat32Array, metal: float) -> Array[bool]:
	var paid: Array[bool] = []
	for price in prices:
		paid.append(metal >= price)
		if metal >= price:
			metal -= price
	return paid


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


## The cost of the next wave, with one part for each squad. The metal of the player fills it.
class WaveBar extends Control:
	const HEIGHT := 26.0
	## Narrower parts have no line between them.
	const NARROW := 5.0

	var _metal := 0
	var _cost := 0
	var _paid := PackedFloat32Array()
	var _waiting := PackedFloat32Array()
	var _left_out := PackedFloat32Array()


	func _init() -> void:
		custom_minimum_size.y = HEIGHT
		tooltip_text = "Your metal, and what your squads cost with each wave\nEach part is one squad. Bright: paid. Pale: paid before the wave comes.\nRed: stays at home."


	func follow(metal: float, cost: float, paid: PackedFloat32Array, waiting: PackedFloat32Array, left_out: PackedFloat32Array) -> void:
		if floori(metal) == _metal and roundi(cost) == _cost and paid == _paid and waiting == _waiting and left_out == _left_out:
			return
		_metal = floori(metal)
		_cost = roundi(cost)
		_paid = paid
		_waiting = waiting
		_left_out = left_out
		queue_redraw()


	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Style.SOOT)
		var x := 0.0
		# What is left after the squads that are paid already saves up for the next ones.
		var rest := float(_metal)
		for price in _paid:
			rest -= price
			x = _draw_part(x, price, price, Style.WHITE_HEAT, Style.WHITE_HEAT)
		for price in _waiting:
			x = _draw_part(x, price, clampf(rest, 0.0, price), Style.WHITE_HEAT, Color(Style.WHITE_HEAT, 0.28))
			rest -= price
		for price in _left_out:
			x = _draw_part(x, price, clampf(rest, 0.0, price), Style.EMBER, Style.DRIED_BLOOD)
			rest -= price
		var frame := Style.EMBER if not _left_out.is_empty() else Style.WHITE_HEAT if _waiting.is_empty() and _cost > 0 else Color(Style.BRASS, 0.7)
		draw_rect(Rect2(Vector2.ZERO, size), frame, false, 2.0)
		Hud._draw_centered(self, "%d / %d" % [_metal, _cost], Vector2(0, 20), size.x, 19)


	## Returns where the next part starts.
	func _draw_part(x: float, price: float, filled: float, bright: Color, pale: Color) -> float:
		var width := size.x * price / _cost
		draw_rect(Rect2(x, 0, width, size.y), pale)
		draw_rect(Rect2(x, 0, width * filled / price, size.y), bright.darkened(0.25))
		draw_rect(Rect2(x, 0, width * filled / price, size.y * 0.4), bright.darkened(0.1))
		if width >= NARROW and x > 0.0:
			draw_rect(Rect2(x - 1.0, 0, 2, size.y), Style.SOOT)
		return x + width
