class_name TitleBlock
extends Control
## The title block of the drawing: the name of the PC, which the player can write, and its
## values. Each value has a tooltip that shows how the game calculates it.

const SIZE: Vector2 = Vector2(420.0, 170.0)
const ROWS: Array[float] = [0.0, 58.0, 114.0]
const NAME_WIDTH: float = 190.0
const NAME_LARGEST: int = 38
const NAME_SMALLEST: int = 15
## The row, the left side, and the width of each value.
const CELLS: Dictionary[String, Rect2] = {
	"drawing": Rect2(190.0, 0.0, 96.0, 58.0), "drawn": Rect2(286.0, 0.0, 134.0, 58.0),
	"speed": Rect2(0.0, 58.0, 104.0, 56.0), "memory": Rect2(104.0, 58.0, 94.0, 56.0),
	"model": Rect2(198.0, 58.0, 118.0, 56.0), "price": Rect2(316.0, 58.0, 104.0, 56.0),
	"now": Rect2(0.0, 114.0, 96.0, 56.0), "full": Rect2(96.0, 114.0, 324.0, 56.0),
}
const HEADS: Dictionary[String, String] = {
	"drawing": "DRAWING", "drawn": "DRAWN / CHECKED", "speed": "SPEED", "memory": "CARD MEMORY",
	"model": "LARGEST MODEL", "price": "PRICE OF PARTS", "now": "POWER NOW",
	"full": "WITH ALL PARTS",
}

var name_field: LineEdit

var _texts: Dictionary[String, String] = {}
var _cells: Dictionary[String, StatusBar.Value] = {}
## The watts now and with all parts, as a share of the power supply.
var _share_now: float = 0.0
var _share_full: float = 0.0
var _capacity: float = 0.0


func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for name: String in CELLS:
		var cell: StatusBar.Value = StatusBar.Value.new()
		cell.position = CELLS[name].position
		cell.size = CELLS[name].size
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.paint = _paint_cell.bind(name)
		_cells[name] = cell
		_texts[name] = ""
		add_child(cell)
	name_field = LineEdit.new()
	name_field.position = Vector2(8.0, 6.0)
	name_field.size = Vector2(NAME_WIDTH - 16.0, 46.0)
	name_field.max_length = 20
	name_field.placeholder_text = "Name"
	name_field.tooltip_text = "The name of the PC. Click it to write a different one."
	_style_name()
	name_field.text_changed.connect(func(_text: String) -> void: fit_name())
	add_child(name_field)


func text_of(name: String) -> String:
	return _texts[name]


func tip_of(name: String) -> String:
	return _cells[name].tooltip_text


## A long name gets a smaller size, so that all of it shows.
func fit_name() -> void:
	var used: int = NAME_LARGEST
	while used > NAME_SMALLEST and Ink.width_of(ArtFonts.head_tight(), name_field.text, used) \
			> name_field.size.x - 14.0:
		used -= 1
	name_field.add_theme_font_size_override("font_size", used)


func show_desk(state: GameState, desk: BuildDesk) -> void:
	var build: PcBuild = desk.build
	var number: int = state.machines.size() + 1
	for index: int in state.machines.size():
		if state.machines[index].id == desk.machine_id:
			number = index + 1
	_show("drawing", "WW-%04d" % number, "The number of the PC in the rack.")
	_show("drawn", "owner / nobody", "The owner drew this. Nobody checked it.")
	_show("price", UiKit.money(build.price()), _price_tip(build))
	_show_skills(build)
	_show_power(build, desk.plan())


func _show(name: String, text: String, tip: String) -> void:
	_cells[name].tooltip_text = tip
	if _texts[name] != text:
		_texts[name] = text
		_cells[name].queue_redraw()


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
	_capacity = 0.0 if supplies.is_empty() else supplies[0].num("capacity_w")
	_share_now = now / _capacity if _capacity > 0.0 else 0.0
	_share_full = full / _capacity if _capacity > 0.0 else 0.0
	_show("now", "%s W" % UiKit.count(ceili(now)), "The parts in place at full load.\n" + _watts(build))
	var text: String = "%s W" % UiKit.count(ceili(full))
	if _capacity > 0.0:
		text += " of %s W" % UiKit.count(floori(_capacity))
	var tip: String = "The full PC at work, with a free part for each type that is not in place.\n" \
			+ _watts(plan)
	tip += "\nNo power supply yet." if _capacity <= 0.0 else "\nThe power supply gives %s W.%s" % [
		UiKit.count(floori(_capacity)), "" if _share_full <= 1.0 else " The PC turns off when it works."]
	_show("full", text, tip)
	_cells["full"].queue_redraw()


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


func _style_name() -> void:
	for state: String in ["normal", "focus"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = Color(Tone.BLUE_HIGH, 1.0 if state == "focus" else 0.0)
		box.border_color = Tone.SPOT if state == "focus" else Tone.PAPER
		box.border_width_bottom = 2 if state == "focus" else 0
		box.content_margin_left = 6.0
		box.content_margin_right = 6.0
		name_field.add_theme_stylebox_override(state, box)
	name_field.add_theme_font_override("font", ArtFonts.head_tight())
	name_field.add_theme_color_override("font_color", Tone.PAPER)
	name_field.add_theme_color_override("font_selected_color", Tone.PAPER)
	name_field.add_theme_color_override("font_placeholder_color", Tone.PAPER_OLD)
	name_field.add_theme_color_override("caret_color", Tone.SPOT)
	name_field.add_theme_color_override("selection_color", Color(Tone.SPOT, 0.4))


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	ink.box(Rect2(Vector2.ZERO, SIZE), Tone.BLUE)
	ink.frame(Rect2(Vector2.ZERO, SIZE), Tone.PAPER, 2.2)
	for row: float in ROWS.slice(1):
		ink.box(Rect2(0.0, row, SIZE.x, 1.4), Tone.PAPER)
	for name: String in CELLS:
		if CELLS[name].position.x > 0.0:
			ink.box(Rect2(CELLS[name].position, Vector2(1.4, CELLS[name].size.y)), Tone.PAPER)


func _paint_cell(ink: Ink, name: String) -> void:
	var font: Font = ArtFonts.typed_bold()
	var wide: float = CELLS[name].size.x - 16.0
	ink.text(ArtFonts.head(), Vector2(10.0, 20.0), HEADS[name], 11, Tone.PAPER)
	var is_weak: bool = name == "full" and _share_full > 1.0
	ink.text(font, Vector2(10.0, 42.0), _texts[name],
			StatusSkin.fit(font, _texts[name], 14, wide if name != "full" else 146.0),
			Tone.SPOT if is_weak else Tone.PAPER)
	if name != "full" or _capacity <= 0.0:
		return
	# The hatch is what the parts in place need, and the full bar is the full PC.
	var scale: Rect2 = Rect2(164.0, 30.0, 146.0, 9.0)
	var full: Rect2 = Rect2(scale.position, Vector2(scale.size.x * minf(_share_full, 1.0), scale.size.y))
	ink.box(full, Tone.SPOT if is_weak else Tone.PAPER)
	ink.hatch_box(Rect2(scale.position, Vector2(scale.size.x * minf(_share_now, 1.0), scale.size.y)),
			3.0, 45.0, Tone.BLUE, 1.2)
	ink.frame(scale, Tone.PAPER, 1.2)
	ink.text(ArtFonts.head(), Vector2(scale.position.x, 20.0), "0", 11, Tone.PAPER)
	ink.text_right(ArtFonts.head(), Vector2(scale.end.x, 20.0), "%s W" % UiKit.count(floori(_capacity)),
			11, Tone.PAPER)
