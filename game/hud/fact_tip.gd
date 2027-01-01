class_name FactTip
extends VBoxContainer
## A tooltip with a text and a table: what something does now, and after the next upgrade.

const BETTER := Color(0.50, 0.90, 0.55)


## The first line of `text` is the title. For `facts` see `GameSim.ability_facts`. `note` is the
## last line, for example the key for an upgrade.
static func create(text: String, facts: Array, note := "") -> FactTip:
	var tip := FactTip.new()
	tip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tip.add_theme_constant_override("separation", 6)
	var title := Style.label(text.get_slice("\n", 0), 20, Style.WHITE_HEAT)
	title.add_theme_font_override("font", Style.BOLD_FONT)
	tip.add_child(title)
	if "\n" in text:
		tip.add_child(Style.label(text.substr(text.find("\n") + 1), 16))
	if not facts.is_empty():
		tip.add_child(Overlay.Rule.create(240))
		tip.add_child(_table(facts))
	if note != "":
		tip.add_child(Style.label(note, 15, Style.EMBER))
	return tip


static func _table(facts: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 1)
	for fact: Dictionary in facts:
		grid.add_child(Style.label(TranslationServer.translate(fact.name), 15, Color(Style.BONE, 0.8)))
		var has_next: bool = fact.next >= 0.0
		var now := Style.label(_number(fact.now, "" if has_next else fact.unit), 15)
		var next := Style.label("→ " + _number(fact.next, fact.unit) if has_next else "", 15, BETTER)
		now.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for label: Label in [now, next]:
			label.add_theme_font_override("font", Style.BOLD_FONT)
			grid.add_child(label)
	return grid


static func _number(value: float, unit: String) -> String:
	# Half a point of damage says nothing.
	var is_whole := absf(value - roundf(value)) < 0.05 or value >= 100.0 or unit == "" and value >= 10.0
	var text := str(roundi(value)) if is_whole else Language.decimal(snappedf(value, 0.1))
	# Only units of measure. The name says what "drones" are.
	return text + " " + unit if unit in ["s", "m", "m/s", "%"] else text
