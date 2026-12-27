class_name BuildSheet
extends PanelContainer
## The text on the sheet on the wall above the workbench: the name of the PC, its values, the next
## step, and the button that ends the work. The 3D room has the paper. In the dark, that paper is
## too dark for the ink, so this control has its own paper then. `WorkshopScene` puts the buttons into `row`.

const HIGH: float = 90.0
## The values from left to right, and their heads.
const CELLS: Dictionary[String, String] = {
	"now": "Now, W", "full": "All parts, W", "speed": "Speed, TFLOPS", "memory": "Memory, GB",
	"model": "Model, billion", "tokens": "Text, billion", "price": "Price",
}

var name_field: LineEdit
var hint_label: Label
## The line with the hint. The buttons come after it.
var row: HBoxContainer

## The gap between two values, and how much smaller their letters are, from the best look to the last one.
const LOOKS: Array[Vector2i] = [Vector2i(22, 0), Vector2i(18, 0), Vector2i(16, 1), Vector2i(14, 2), Vector2i(14, 3), Vector2i(14, 4)]

var _low: MarginContainer
var _top: HBoxContainer
## The width of the paper for the text, or 0 before the first layout.
var _wide: float = 0.0
var _labels: Dictionary[String, Label] = {}
var _is_dark: bool = false
var _wall: StyleBoxEmpty = StyleBoxEmpty.new()


func _init() -> void:
	theme = PaperTheme.build()
	_wall.set_content_margin_all(5.0)
	add_theme_stylebox_override("panel", _wall)
	var body: VBoxContainer = UiKit.column(2)
	add_child(body)
	_top = UiKit.row(10)
	body.add_child(_top)
	name_field = LineEdit.new()
	name_field.custom_minimum_size = Vector2(92.0, 34.0)
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.max_length = 20
	name_field.placeholder_text = "Name"
	name_field.tooltip_text = "The name of the PC. Click it to write a different one."
	_top.add_child(name_field)
	for name: String in CELLS:
		var cell: VBoxContainer = UiKit.column(0)
		cell.add_child(UiKit.label(CELLS[name], "SmallLabel"))
		var value: Label = UiKit.label("", "NumberLabel")
		value.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.add_child(value)
		_labels[name] = value
		_top.add_child(cell)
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
	minimum_size_changed.connect(_use_width)


func _notification(what: int) -> void:
	# The setting for large text gives the theme new sizes.
	if what == NOTIFICATION_THEME_CHANGED and _wide > 0.0:
		fit.call_deferred()


## Puts the text on the paper. The lowest line stays free of the tape at the two low corners. `tape` is the
## space at the left and at the right, in pixels.
func lay(paper: Rect2, tape: Vector2) -> void:
	_low.add_theme_constant_override("margin_left", int(tape.x))
	_low.add_theme_constant_override("margin_right", int(tape.y))
	_wide = paper.size.x
	position = paper.position
	size = paper.size
	fit()


## Gives the values the largest letters with which they fit on the paper.
func fit() -> void:
	if _wide <= 0.0:
		return
	var best: Vector2i = LOOKS[-1]
	for look: Vector2i in LOOKS:
		if _wide_of(look) <= _wide:
			best = look
			break
	_top.add_theme_constant_override("separation", best.x)
	for value: Label in _labels.values():
		for label: Label in _cell(value):
			label.add_theme_font_size_override("font_size", _letter(label) - best.y)
	_use_width()


## The sheet has the width of the paper. The engine finds a smaller least size only later, so this comes again.
func _use_width() -> void:
	if _wide > 0.0:
		size.x = _wide


## The head of a value, and the value.
func _cell(value: Label) -> Array[Label]:
	return [value.get_parent().get_child(0) as Label, value]


## The size of the letters of a label in the theme.
func _letter(label: Label) -> int:
	return theme.get_font_size("font_size", label.theme_type_variation)


## The width of the line with the values in one look. The layout knows it only in the next frame.
func _wide_of(look: Vector2i) -> float:
	var out: float = 2.0 * _wall.get_margin(SIDE_LEFT) + name_field.custom_minimum_size.x
	for value: Label in _labels.values():
		var most: float = 0.0
		for label: Label in _cell(value):
			most = maxf(most, theme.get_font("font", label.theme_type_variation).get_string_size(
					Language.of(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _letter(label) - look.y).x)
		out += ceilf(most) + 1.0 + float(look.x)
	return out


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
	fit()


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
	# A machine calculates these values from its parts, so this screen does the same.
	var machine: Machine = Machine.new()
	machine.build = build
	_show_tokens(machine)
	var cards: Array[Part] = build.parts_in("gpu")
	if cards.is_empty():
		for name: String in ["speed", "memory", "model"]:
			_show(name, "no card", "A PC needs a graphics card to train or serve a model.")
			_mark(name, false)
		return
	var speeds: PackedStringArray = PackedStringArray()
	var sizes: PackedStringArray = PackedStringArray()
	for card: Part in cards:
		speeds.append("%s: %s TFLOPS x %d percent" % [
			card.name, UiKit.number(card.num("tflops")), roundi(card.num("efficiency") * 100.0)])
		sizes.append("%s: %s GB" % [card.name, UiKit.number(card.num("vram_gb"))])
	_show_speed(machine, "%s\n= %s TFLOPS in training" % [
		"\n".join(speeds), UiKit.number(machine.speed_tflops)])
	_show_memory(machine, "%s\n= %s GB of card memory" % [
		"\n".join(sizes), UiKit.number(machine.memory_gb)])


## The speed of the cards, and the part of it that the processor feeds.
func _show_speed(machine: Machine, cards: String) -> void:
	var needed: int = ModelMath.cores_for(machine.asked_tflops)
	var processors: Array[Part] = machine.build.parts_in("cpu")
	if processors.is_empty():
		_show("speed", UiKit.number(machine.speed_tflops),
				cards + "\nNo processor yet. These cards need %d cores." % needed)
		_mark("speed", false)
		return
	var is_limit: bool = machine.fed_tflops < machine.speed_tflops
	var text: String = UiKit.number(machine.speed_tflops)
	var fed: String = "The processor feeds %s cores x %s = %s TFLOPS." % [UiKit.number(processors[0].num("cores")),
			UiKit.number(ModelMath.TFLOPS_FOR_CORE), UiKit.number(machine.fed_tflops)]
	if machine.asked_tflops < machine.speed_tflops:
		fed = "A server card reads most of its text directly from the drives, so it needs only %d cores.\nThe %s cores feed %s TFLOPS." % [
				ModelMath.cores_for(ModelMath.SERVER_CARD_TFLOPS), UiKit.number(processors[0].num("cores")), UiKit.number(machine.fed_tflops)]
	_show("speed", "%s of %s" % [UiKit.number(machine.fed_tflops), text] if is_limit else text,
			"%s\n%s\n%s" % [cards, fed,
				"The processor is the limit. These cards need %d cores." % needed if is_limit
				else "The cards are the limit. More cores give nothing."])
	_mark("speed", is_limit)


## The memory of the cards, and the part of it that the memory of the PC feeds.
func _show_memory(machine: Machine, cards: String) -> void:
	var needed: String = UiKit.number(machine.memory_gb * ModelMath.PC_GB_FOR_CARD_GB)
	var has_kit: bool = machine.pc_memory_gb > 0.0
	var usable: float = machine.usable_memory_gb() if has_kit else machine.memory_gb
	var is_limit: bool = usable < machine.memory_gb
	var text: String = UiKit.number(machine.memory_gb)
	var help: String = "No PC memory yet. These cards need %s GB of it." % needed
	if has_kit:
		help = "%s GB of PC memory feed %s GB of card memory.\n" % [
			UiKit.number(machine.pc_memory_gb), UiKit.number(machine.pc_memory_gb / ModelMath.PC_GB_FOR_CARD_GB)]
		help += "The PC memory is the limit. These cards need %s GB of it." % needed if is_limit \
				else "The cards are the limit. More PC memory gives nothing."
	_show("memory", "%s of %s" % [UiKit.number(usable), text] if is_limit else text, cards + "\n" + help)
	_mark("memory", is_limit)
	_show("model", PartFacts.model_text(usable).trim_suffix(" billion"), PartFacts.model_help(usable))


func _show_tokens(machine: Machine) -> void:
	if machine.drive_gb <= 0.0:
		_show("tokens", "no drive", "The training text must fit on the drives.")
		return
	var most: String = PartFacts.tokens_text(machine.most_tokens_b())
	_show("tokens", most,
			"The training text must fit on the drives.\n(%s GB - %s GB for the system) / %s GB = %s billion tokens" % [
				UiKit.number(machine.drive_gb), UiKit.number(ModelMath.SYSTEM_GB),
				UiKit.number(ModelMath.GB_FOR_TOKENS), most])


## A value that a different part holds back is red.
func _mark(name: String, is_bad: bool) -> void:
	_labels[name].add_theme_color_override("font_color", PaperTheme.BAD if is_bad else PaperTheme.INK)


## The watts under load of the parts in place, and of the PC with a free part for each type
## that it does not have. A part of a watt counts as a full watt, the same as on the bench.
func _show_power(build: PcBuild, plan: PcBuild) -> void:
	var now: float = 0.0 if build.all_parts().is_empty() else build.load_watts()
	var full: float = maxf(plan.load_watts(), now) if not plan.all_parts().is_empty() else 0.0
	var capacity: float = plan.supply_watts()
	_mark("full", capacity > 0.0 and full > capacity)
	_show("now", UiKit.count(ceili(now)), "The parts in place at full load.\n" + _watts(build))
	var text: String = UiKit.count(ceili(full))
	if capacity > 0.0:
		text = "%s of %s" % [UiKit.count(ceili(full)), UiKit.count(floori(capacity))]
	var tip: String = "The full PC at work, with a free part for each type that is not in place.\n" \
			+ _watts(plan)
	tip += "\nNo power supply yet." if capacity <= 0.0 else "\nThe %s %s W.%s" % [
		"power supply gives" if plan.parts_in("psu").size() == 1 else "power supplies together give",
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
