class_name KindSwitch
extends HBoxContainer
## The choice between an online game and a LAN game.

signal chosen(is_lan: bool)

const NAMES := ["Online", "LAN"]
const MEANINGS := ["You play over the internet. Friends can be anywhere.", "You play in the same network, without the internet."]

var _cards: Array[Button] = []
var _texts: Array[VBoxContainer] = []


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	for i in NAMES.size():
		var card := MatchOptions.card(func() -> void: chosen.emit(i == 1))
		card.button_group = group
		card.custom_minimum_size = Vector2(0, 62)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var texts := MatchOptions.inside(card)
		_texts.append(texts)
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override("separation", -2)
		for text: Label in [Style.label(NAMES[i], 22), Style.label(MEANINGS[i], 15, Color(Style.BONE, 0.75))]:
			text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			texts.add_child(text)
		add_child(card)
		_cards.append(card)


func display(is_lan: bool, may_change := true, tip := "") -> void:
	for i in _cards.size():
		var card := _cards[i]
		var is_chosen := (i == 1) == is_lan
		card.set_pressed_no_signal(is_chosen)
		_texts[i].modulate = Color.WHITE if is_chosen else Color(1, 1, 1, 0.75)
		card.disabled = not may_change
		card.add_theme_stylebox_override("disabled", card.get_theme_stylebox("pressed" if is_chosen else "normal"))
		card.modulate.a = 1.0 if is_chosen or may_change else 0.7
		card.tooltip_text = tip
