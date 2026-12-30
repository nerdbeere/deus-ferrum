class_name CommanderChoice
extends VBoxContainer
## The crests of all commanders to choose from, for playing alone and for the lobby.

signal chosen(kind: int)

var _cards: Dictionary[int, Button] = {}
var _chosen := -1
var _title := Style.title("", 24)
var _summary := Style.label("", 14, Color(Style.BONE, 0.8))


func _ready() -> void:
	add_theme_constant_override("separation", 5)
	add_child(Style.heading("Your commander"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	for kind: int in Commanders.LIST:
		var card := MatchOptions.card(func() -> void: chosen.emit(kind))
		card.custom_minimum_size = Vector2(0, 74)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.tooltip_text = _describe(Commanders.of(kind))
		var picture := crest(kind, 44)
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		MatchOptions.inside(card).add_child(picture)
		card.mouse_entered.connect(_show.bind(kind))
		card.mouse_exited.connect(func() -> void: _show(_chosen))
		row.add_child(card)
		_cards[kind] = card
	add_child(_title)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Without a width, it would wrap after every word and be endlessly high.
	_summary.custom_minimum_size = Vector2(480, 0)
	add_child(_summary)


func display(kind: int) -> void:
	for k in _cards:
		_cards[k].set_pressed_no_signal(k == kind)
	if kind != _chosen:
		_chosen = kind
		_show(kind)


static func crest(kind: int, width: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = Commanders.of(kind).crest
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(width, width * 1.25)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## What the one under the mouse is like, or else the chosen one.
func _show(kind: int) -> void:
	if kind in Commanders.LIST:
		_title.text = Commanders.of(kind).title
		_summary.text = Commanders.of(kind).summary


static func _describe(commander: Dictionary) -> String:
	var lines: PackedStringArray = [commander.passive.tip]
	for i in 4:
		lines.append("%s  %s" % ["QWER"[i], commander.abilities[i].tip])
	return commander.title + "\n\n" + "\n\n".join(lines)
