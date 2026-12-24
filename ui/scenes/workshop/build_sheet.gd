class_name BuildSheet
extends PanelContainer
## The text on the sheet on the wall above the workbench: the name of the PC, its values, the next
## step, and the button that ends the work. The 3D room has the paper. In the dark, that paper is
## too dark for the ink, so this control has its own paper then. `WorkshopScene` puts the buttons into `row`.

const HIGH: float = 90.0
## The values from left to right, and their heads.
const CELLS: Dictionary[String, String] = {
	"now": "Power now", "full": "With all parts", "speed": "Speed", "memory": "Card memory",
	"model": "Largest model", "price": "Price",
}

var name_field: LineEdit
var hint_label: Label
## The line with the hint. The buttons come after it.
var row: HBoxContainer

var _low: MarginContainer
var _labels: Dictionary[String, Label] = {}
var _is_dark: bool = false
var _wall: StyleBoxEmpty = StyleBoxEmpty.new()


func _init() -> void:
	theme = PaperTheme.build()
	_wall.set_content_margin_all(5.0)
	add_theme_stylebox_override("panel", _wall)
	var body: VBoxContainer = UiKit.column(2)
	add_child(body)
	var top: HBoxContainer = UiKit.row(10)
	body.add_child(top)
	name_field = LineEdit.new()
	name_field.custom_minimum_size = Vector2(116.0, 34.0)
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.max_length = 20
	name_field.placeholder_text = "Name"
	name_field.tooltip_text = "The name of the PC. Click it to write a different one."
	top.add_child(name_field)
	for name: String in CELLS:
		var cell: VBoxContainer = UiKit.column(0)
		cell.add_child(UiKit.label(CELLS[name], "SmallLabel"))
		var value: Label = UiKit.label("", "NumberLabel")
		value.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.add_child(value)
		_labels[name] = value
		top.add_child(cell)
	_low = MarginContainer.new()
	body.add_child(_low)
	row = UiKit.row(Palette.S8)
	_low.add_child(row)
	hint_label = UiKit.paragraph("")
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.max_lines_visible = 2
	hint_label.add_theme_constant_override("line_spacing", -3)
	hint_label.custom_minimum_size = Vector2(200.0, 34.0)
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint_label)


## Keeps the lowest line free of the tape at the two low corners of the paper. `room` is the space at the
## left and at the right, in pixels.
func keep_free(room: Vector2) -> void:
	_low.add_theme_constant_override("margin_left", int(room.x))
	_low.add_theme_constant_override("margin_right", int(room.y))


func set_dark(is_dark: bool) -> void:
	if is_dark == _is_dark:
		return
	_is_dark = is_dark
	add_theme_stylebox_override("panel", PaperTheme.sheet(5.0) if is_dark else _wall)


func text_of(name: String) -> String:
	return _labels[name].text


func tip_of(name: String) -> String:
	return _labels[name].tooltip_text


func show_desk(desk: BuildDesk) -> void:
	_show("price", UiKit.money(desk.build.price()), _price_tip(desk.build))
	_show_skills(desk.build)
	_show_power(desk.build, desk.plan())


func _show(name: String, text: String, tip: String) -> void:
	_labels[name].tooltip_text = tip
	if _labels[name].text != text:
		_labels[name].text = text


func _price_tip(build: PcBuild) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for part: Part in build.all_parts():
		lines.append("%s  %s" % [UiKit.money(part.price), part.name])
	lines.append("%s  in total" % UiKit.money(build.price()))
	return "\n".join(lines)


func _show_skills(build: PcBuild) -> void:
	var cards: Array[Part] = build.parts_in("gpu")
	if cards.is_empty():
		for name: String in ["speed", "memory", "model"]:
			_show(name, "no card", "A PC needs a graphics card to train or serve a model.")
		return
	# A machine calculates these values from its parts, so this screen does the same.
	var machine: Machine = Machine.new()
	machine.build = build
	var speeds: PackedStringArray = PackedStringArray()
	var sizes: PackedStringArray = PackedStringArray()
	for card: Part in cards:
		speeds.append("%s: %s TFLOPS x %d percent" % [
			card.name, UiKit.number(card.num("tflops")), roundi(card.num("efficiency") * 100.0)])
		sizes.append("%s: %s GB" % [card.name, UiKit.number(card.num("vram_gb"))])
	_show("speed", "%s TFLOPS" % UiKit.number(machine.speed_tflops), "%s\n= %s TFLOPS in training" % [
		"\n".join(speeds), UiKit.number(machine.speed_tflops)])
	_show("memory", "%s GB" % UiKit.number(machine.memory_gb), "%s\n= %s GB for models" % [
		"\n".join(sizes), UiKit.number(machine.memory_gb)])
	_show("model", PartFacts.model_text(machine.memory_gb), PartFacts.model_help(machine.memory_gb))


## The watts under load of the parts in place, and of the PC with a free part for each type
## that it does not have. A part of a watt counts as a full watt, the same as on the bench.
func _show_power(build: PcBuild, plan: PcBuild) -> void:
	var now: float = 0.0 if build.all_parts().is_empty() else build.load_watts()
	var full: float = maxf(plan.load_watts(), now) if not plan.all_parts().is_empty() else 0.0
	var supplies: Array[Part] = plan.parts_in("psu")
	var capacity: float = 0.0 if supplies.is_empty() else supplies[0].num("capacity_w")
	_labels["full"].add_theme_color_override("font_color",
			PaperTheme.BAD if capacity > 0.0 and full > capacity else PaperTheme.INK)
	_show("now", "%s W" % UiKit.count(ceili(now)), "The parts in place at full load.\n" + _watts(build))
	var text: String = "%s W" % UiKit.count(ceili(full))
	if capacity > 0.0:
		text += " of %s W" % UiKit.count(floori(capacity))
	var tip: String = "The full PC at work, with a free part for each type that is not in place.\n" \
			+ _watts(plan)
	tip += "\nNo power supply yet." if capacity <= 0.0 else "\nThe power supply gives %s W.%s" % [
		UiKit.count(floori(capacity)), "" if full <= capacity else " The PC turns off when it works."]
	_show("full", text, tip)


func _watts(build: PcBuild) -> String:
	if build.all_parts().is_empty():
		return "0 W"
	var lines: PackedStringArray = PackedStringArray()
	for part: Part in build.all_parts():
		if part.watts > 0.0:
			lines.append("%s W  %s" % [UiKit.number(part.watts, 1), part.name])
	lines.append("%s W  fans and small parts" % UiKit.number(PcBuild.BASE_WATTS))
	lines.append("%s W  in total" % UiKit.number(build.load_watts(), 1))
	return "\n".join(lines)
