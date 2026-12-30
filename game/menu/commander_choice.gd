class_name CommanderChoice
extends VBoxContainer
## Cards to choose the own commander, for playing alone and for the lobby.

signal chosen(kind: int)

var _cards: Dictionary[int, Button] = {}


func _ready() -> void:
	add_theme_constant_override("separation", 7)
	add_child(Style.heading("Your commander"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for kind: int in Commanders.LIST:
		var commander := Commanders.of(kind)
		var card := MatchOptions.card(func() -> void: chosen.emit(kind))
		card.custom_minimum_size = Vector2(0, 112)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.tooltip_text = _describe(commander)
		var content := HBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 12)
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		MatchOptions.inside(card).add_child(content)
		content.add_child(crest(kind, 64))
		var texts := VBoxContainer.new()
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_child(texts)
		texts.add_child(Style.title(commander.name, 28))
		var text := Style.label(commander.summary, 14, Color(Style.BONE, 0.8))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(text)
		row.add_child(card)
		_cards[kind] = card


func display(kind: int) -> void:
	for k in _cards:
		_cards[k].set_pressed_no_signal(k == kind)


static func crest(kind: int, width: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = Commanders.of(kind).crest
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(width, width * 1.25)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


static func _describe(commander: Dictionary) -> String:
	var lines: PackedStringArray = [commander.passive.tip]
	for i in 4:
		lines.append("%s  %s" % ["QWER"[i], commander.abilities[i].tip])
	return commander.title + "\n\n" + "\n\n".join(lines)
