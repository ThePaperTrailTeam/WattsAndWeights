class_name BuildSummary
extends PanelContainer
## The state of the build: the parts that are in it, the price, the watts, and what it can do.

## The player wants to see this type in the shop.
signal shop_wanted(type: String)

var title_label: Label
var price_label: Label
var power_label: Label
var speed_label: Label
var memory_label: Label
var model_label: Label
## The place for the name and the buttons below the values.
var footer: VBoxContainer

var _rows: VBoxContainer
var _gauge: Gauge


func _init() -> void:
	var body: VBoxContainer = UiKit.column(Palette.S12)
	add_child(body)
	title_label = UiKit.label("New PC", "HeadLabel")
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(title_label)
	_rows = UiKit.column(Palette.S4)
	body.add_child(_rows)
	body.add_child(HSeparator.new())

	var values: VBoxContainer = UiKit.column(6)
	body.add_child(values)
	price_label = _value(values, "Price of the parts")
	power_label = _value(values, "Power")
	_gauge = Gauge.new()
	values.add_child(_gauge)
	body.add_child(HSeparator.new())
	var skills: VBoxContainer = UiKit.column(6)
	body.add_child(skills)
	skills.add_child(UiKit.label("What it can do", "CapsLabel"))
	speed_label = _value(skills, "Training speed")
	memory_label = _value(skills, "Card memory")
	model_label = _value(skills, "Largest model")
	body.add_child(UiKit.spring())
	footer = UiKit.column(Palette.S8)
	body.add_child(footer)


## `owned` has the types of which the player has a free part, and `ordered` has the types that
## are on the way.
func show_build(build: PcBuild, owned: Array[String], ordered: Array[String]) -> void:
	UiKit.clear(_rows)
	for slot: String in PcBuild.SLOTS:
		_rows.add_child(_part_row(slot, build.parts_in(slot), owned.has(slot), ordered.has(slot)))
	_show_price(build)
	_show_power(build)
	_show_skills(build)


func _part_row(slot: String, parts: Array[Part], is_owned: bool,
		is_ordered: bool) -> Control:
	var line: HBoxContainer = UiKit.row()
	line.custom_minimum_size.y = 20.0
	var is_done: bool = not parts.is_empty()
	line.add_child(UiKit.icon(
			"check" if is_done else "minus", 14, Palette.GOOD if is_done else Palette.TEXT_OFF))
	line.add_child(UiKit.label(
			PartFacts.NAMES[slot], "" if is_done else "DimLabel", PartFacts.PURPOSES[slot]))
	if is_done:
		var names: PackedStringArray = PackedStringArray()
		for part: Part in parts:
			names.append(part.name)
		var name_label: Label = UiKit.label(
				names[0] if names.size() == 1 else "%d parts" % names.size(), "SmallLabel",
				"\n".join(names))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(name_label)
		return line
	line.add_child(UiKit.spring())
	if is_owned or is_ordered:
		line.add_child(UiKit.label("In your parts" if is_owned else "On the way", "SmallLabel"))
		return line
	var link: LinkButton = LinkButton.new()
	link.text = "Buy" if slot != "gpu" else "Buy, to train models"
	link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.add_theme_font_size_override("font_size", Palette.FONT_SMALL)
	link.tooltip_text = "Show %s in the shop" % PartFacts.PLURALS[slot].to_lower()
	link.pressed.connect(func() -> void: shop_wanted.emit(slot))
	line.add_child(link)
	return line


func _show_price(build: PcBuild) -> void:
	price_label.text = UiKit.money(build.price())
	var lines: PackedStringArray = PackedStringArray()
	for part: Part in build.all_parts():
		lines.append("%s  %s" % [UiKit.money(part.price), part.name])
	lines.append("%s  in total" % UiKit.money(build.price()))
	UiKit.tip(price_label, "\n".join(lines))


func _show_power(build: PcBuild) -> void:
	var watts: float = build.load_watts() if not build.all_parts().is_empty() else 0.0
	var supplies: Array[Part] = build.parts_in("psu")
	var capacity: float = 0.0 if supplies.is_empty() else supplies[0].num("capacity_w")
	var share: float = watts / capacity if capacity > 0.0 else 0.0
	_gauge.share = share
	power_label.text = "%s W" % UiKit.count(roundi(watts))
	if capacity > 0.0:
		power_label.text += " of %s W" % UiKit.count(roundi(capacity))
	UiKit.tint(power_label, Palette.TEXT if share <= 0.8 else (
			Palette.WARN if share <= 1.0 else Palette.BAD))
	var lines: PackedStringArray = PackedStringArray(["The watts under load:"])
	for part: Part in build.all_parts():
		if part.watts > 0.0:
			lines.append("%s W  %s" % [UiKit.number(part.watts, 1), part.name])
	if watts > 0.0:
		lines.append("%s W  fans and small parts" % UiKit.number(PcBuild.BASE_WATTS))
		lines.append("%s W  in total" % UiKit.number(watts, 1))
	lines.append("No power supply yet." if capacity <= 0.0 else "The power supply gives %s W.%s" % [
		UiKit.count(roundi(capacity)), "" if share <= 1.0 else "\nThe PC turns off when it works."])
	UiKit.tip(power_label, "\n".join(lines))


func _show_skills(build: PcBuild) -> void:
	# A machine calculates these values from its parts, so this screen does the same.
	var machine: Machine = Machine.new()
	machine.build = build
	var cards: Array[Part] = build.parts_in("gpu")
	if cards.is_empty():
		for label: Label in [speed_label, memory_label, model_label]:
			label.text = "No card"
			UiKit.tint(label, Palette.TEXT_DIM)
			UiKit.tip(label, "A PC needs a graphics card to train or serve a model.")
		return
	var speeds: PackedStringArray = PackedStringArray()
	var sizes: PackedStringArray = PackedStringArray()
	for card: Part in cards:
		speeds.append("%s: %s TFLOPS x %d percent" % [
			card.name, UiKit.number(card.num("tflops")), roundi(card.num("efficiency") * 100.0)])
		sizes.append("%s: %s GB" % [card.name, UiKit.number(card.num("vram_gb"))])
	for label: Label in [speed_label, memory_label, model_label]:
		UiKit.tint(label, Palette.TEXT)
	speed_label.text = "%s TFLOPS" % UiKit.number(machine.speed_tflops)
	UiKit.tip(speed_label, "%s\n= %s TFLOPS in training" % [
		"\n".join(speeds), UiKit.number(machine.speed_tflops)])
	memory_label.text = "%s GB" % UiKit.number(machine.memory_gb)
	UiKit.tip(memory_label, "%s\n= %s GB for models" % [
		"\n".join(sizes), UiKit.number(machine.memory_gb)])
	model_label.text = PartFacts.model_text(machine.memory_gb)
	UiKit.tip(model_label, PartFacts.model_help(machine.memory_gb))


func _value(parent: Container, name: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	parent.add_child(line)
	line.add_child(UiKit.label(name, "DimLabel"))
	line.add_child(UiKit.spring())
	var number: Label = UiKit.label("", "NumberLabel")
	line.add_child(number)
	return number


## A thin line that shows a share of a limit.
class Gauge:
	extends Control

	var share: float = 0.0:
		set(value):
			if value != share:
				share = value
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 3.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.LINE)
		var width: float = size.x * clampf(share, 0.0, 1.0)
		if width > 0.0:
			draw_rect(Rect2(0.0, 0.0, maxf(width, 2.0), size.y), Palette.load_color(share))
