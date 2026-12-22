class_name RackPlace
extends StatusBar.Item
## One place of the rack: the machine, and its label on the shelf below it. A place with no
## machine is free. A click selects the place.

## The room for the machine, and the full size with the label.
const MACHINE_HIGH: float = 222.0
const SIZE: Vector2 = Vector2(296.0, 294.0)
const MACHINE_ROOM: Vector2 = Vector2(212.0, 212.0)
const LARGEST_SCALE: float = 0.6
## The place of the label below the machine, and its size.
const LABEL: Rect2 = Rect2(10.0, 238.0, 280.0, 56.0)
const HEAT: Rect2 = Rect2(186.0, 0.0, 44.0, 44.0)
const WATTS: Rect2 = Rect2(234.0, 0.0, 46.0, 44.0)
const SLIP: Rect2 = Rect2(0.0, 24.0, 178.0, 20.0)
const HOLES: int = 24
const TURNS: Array[float] = [-1.0, 0.6, -0.5, 0.8, -0.7, 0.9, -0.4, 0.5]

var index: int = 0
## 0 for a free place.
var machine_id: int = 0
var is_selected: bool = false:
	set(value):
		if value != is_selected:
			is_selected = value
			_front.queue_redraw()

var _art: MachineArt
var _build: PcBuild
var _label: RackLabel
var _note: String = ""
var _front: StatusBar.Value


func _init() -> void:
	super()
	focus_mode = Control.FOCUS_NONE
	size = SIZE
	paint = func(_ink: Ink, _me: Button) -> void: pass
	_art = MachineArt.new()
	add_child(_art)
	_front = StatusBar.Value.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.paint = _paint
	add_child(_front)
	mouse_entered.connect(_front.queue_redraw)
	mouse_exited.connect(_front.queue_redraw)


## A place with no machine.
func show_free() -> void:
	if machine_id == 0 and _label == null and not tooltip_text.is_empty():
		return
	machine_id = 0
	_build = null
	_art.build = null
	_label = null
	_note = ""
	tooltip_text = "A free place. Build a PC for it in the workshop."
	_front.queue_redraw()


## `is_new` plays the start of the machine.
func show_machine(state: GameState, machine: Machine, note: String, is_new: bool) -> void:
	machine_id = machine.id
	if machine.build != _build:
		_build = machine.build
		var real: Vector2 = PartSizes.size_mm(_build.parts_in("case")[0], PartArt.View.FREE)
		_art.px_per_mm = minf(minf(MACHINE_ROOM.x / real.x, MACHINE_ROOM.y / real.y), LARGEST_SCALE)
		_art.build = _build
		# The feet of the case stand on the shelf.
		_art.position = Vector2(14.0, MACHINE_HIGH - _art.size.y - 6.0 * _art.px_per_mm).round()
	var label: RackLabel = RackLabel.of(state, machine)
	var is_dark: bool = not state.breaker_on
	if _art.dark != is_dark:
		_art.dark = is_dark
	if is_new and machine.is_on:
		_art.start()
	elif _art.powered != machine.is_on:
		_art.powered = machine.is_on
	var load: float = 0.0 if machine.supply_watts <= 0.0 else \
			clampf(machine.watts() / machine.supply_watts, 0.0, 1.0)
	if not is_equal_approx(_art.load, load):
		_art.load = load
	if _label == null or label.key() != _label.key() or note != _note:
		_label = label
		_note = note
		tooltip_text = _tip(machine, label)
		_front.queue_redraw()


## With a pause, the fans and a start stand still.
func set_running(is_running: bool) -> void:
	_art.process_mode = Node.PROCESS_MODE_INHERIT if is_running else Node.PROCESS_MODE_DISABLED


## The text with an end of three dots, if it is wider than `room`.
static func cut(font: Font, text: String, size_px: int, room: float) -> String:
	if Ink.width_of(font, text, size_px) <= room:
		return text
	var short: String = text
	while not short.is_empty() and Ink.width_of(font, short + "...", size_px) > room:
		short = short.left(-1)
	return short.strip_edges(false) + "..."


## Draws a label from its top left corner. Each value has the same place on each label.
static func draw_label(ink: Ink, label: RackLabel, place: int, is_here: bool) -> void:
	var room: float = SLIP.size.x if label.share < 0.0 else SLIP.size.x - 50.0
	var name: String = label.name.to_upper()
	var name_px: int = maxi(StatusSkin.fit(ArtFonts.head(), name, 15, room - 16.0), 12)
	name = cut(ArtFonts.head(), name, name_px, room - 16.0)
	var tape: Rect2 = Rect2(0.0, 0.0, Ink.width_of(ArtFonts.head(), name, name_px) + 16.0, 19.0)
	ink.tilt(tape.get_center(), TURNS[place])
	Metal.label_tape(ink, tape, name, name_px, Tone.SPOT if is_here else Tone.NIGHT_0)
	ink.upright()
	ink.box(SLIP, Tone.BONE if label.is_on else Metal.KEY_SIDE)
	var job: String = label.job.to_upper()
	var job_px: int = maxi(StatusSkin.fit(ArtFonts.typed_bold(), job, 12, SLIP.size.x - 10.0), 10)
	ink.text(ArtFonts.typed_bold(), SLIP.position + Vector2(6.0, 14.5),
			cut(ArtFonts.typed_bold(), job, job_px, SLIP.size.x - 10.0), job_px, Tone.NIGHT_0)
	if label.share >= 0.0:
		ink.text_right(ArtFonts.typed_bold(), Vector2(SLIP.end.x, 15.0),
				"%d %%" % floori(label.share * 100.0), 15, Tone.BONE)
		# A punched tape: one hole for each part of the run that is done.
		ink.box(Rect2(0.0, 46.0, SLIP.size.x, 9.0), Metal.PLATE)
		for hole: int in HOLES:
			if float(hole + 1) / float(HOLES) <= label.share + 0.0001:
				ink.disc(Vector2(6.0 + float(hole) * 7.2, 50.5), 2.3, Tone.NIGHT_0)
	_plate(ink, HEAT, "°C", label.heat, Tone.RED if label.is_hot else Metal.PLATE, label.is_on)
	_plate(ink, WATTS, "W", label.watts, Metal.PLATE, label.is_on)


static func _plate(ink: Ink, rect: Rect2, unit: String, value: String, face: Color,
		is_on: bool) -> void:
	ink.box(Rect2(rect.position + Vector2(2.0, 2.0), rect.size), Tone.NIGHT_0)
	ink.box(rect, face if is_on else Metal.KEY_SIDE)
	ink.frame(rect.grow(-2.5), Tone.NIGHT_0, 1.2)
	ink.text(ArtFonts.head(), rect.position + Vector2(6.0, 15.0), unit, 11, Tone.NIGHT_0)
	ink.text_center(ArtFonts.typed_bold(), Vector2(rect.get_center().x, rect.end.y - 8.0), value,
			StatusSkin.fit(ArtFonts.typed_bold(), value, 19, rect.size.x - 6.0), Tone.NIGHT_0)


func _paint(ink: Ink) -> void:
	if _label == null:
		_paint_free(ink)
	else:
		var move: Transform2D = Transform2D(0.0, LABEL.position)
		_front.draw_set_transform_matrix(move)
		draw_label(Shifted.new(_front, move), _label, index, is_selected)
		_front.draw_set_transform_matrix(Transform2D.IDENTITY)
		if _label.is_hot:
			_paint_heat(ink)
		if not _note.is_empty():
			_paint_note(ink)
	if is_selected or is_hovered():
		_brackets(ink, Rect2(2.0, 2.0, SIZE.x - 4.0, SIZE.y - 2.0),
				Tone.SPOT if is_selected else Tone.TINT)


## The dust shows where a case can stand.
func _paint_free(ink: Ink) -> void:
	var color: Color = Tone.TINT if is_hovered() or is_selected else Tone.NIGHT_2
	var mark: Rect2 = Rect2(20.0, 18.0, 200.0, MACHINE_HIGH - 18.0)
	ink.dashes(PackedVector2Array([
		Vector2(mark.position.x, mark.end.y), mark.position, Vector2(mark.end.x, mark.position.y),
		mark.end,
	]), color, 1.4, 6.0, 5.0)
	if is_hovered() or is_selected:
		ink.text_center(ArtFonts.head(), mark.get_center(), "BUILD A PC", 15, Tone.BONE)
	Metal.label_tape(ink, Rect2(LABEL.position, Vector2(46.0, 18.0)), "FREE", 14, Tone.NIGHT_2)


## Hot air above the machine: three hard lines, and a tag with the lost speed.
func _paint_heat(ink: Ink) -> void:
	for line: int in 3:
		var x: float = 240.0 + float(line) * 15.0
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in 7:
			points.append(Vector2(x + (5.0 if step % 2 == 0 else -5.0),
					146.0 - float(step) * 17.0 - float(line % 2) * 12.0))
		ink.edge(points, Tone.RED, 2.4, false)
	var tag: Rect2 = Rect2(226.0, 158.0, 62.0, 40.0)
	ink.tilt(tag.position, 6.0)
	ink.box(Rect2(tag.position + Vector2(3.0, 3.0), tag.size), Tone.NIGHT_0)
	ink.box(tag, Tone.RED)
	ink.frame(tag.grow(-3.0), Tone.NIGHT_0, 1.2)
	ink.icon("warning", tag.position + Vector2(5.0, 5.0), 16.0, Tone.NIGHT_0)
	ink.text(ArtFonts.head(), tag.position + Vector2(24.0, 18.0), "HOT", 14, Tone.NIGHT_0)
	ink.text(ArtFonts.typed_bold(), tag.position + Vector2(8.0, 33.0), _label.slower, 12, Tone.NIGHT_0)
	ink.upright()


## The note of the owner, on masking tape.
func _paint_note(ink: Ink) -> void:
	var lines: int = Ink.line_count(ArtFonts.hand(), _note, RackNotes.FONT_SIZE, RackNotes.WIDTH)
	var high: float = 8.0 + 19.0 * float(lines)
	var note: Rect2 = Rect2(56.0, 128.0 - high / 2.0, RackNotes.WIDTH + 18.0, high)
	ink.tilt(note.get_center(), 3.0 if index % 2 == 0 else -2.5)
	ink.box(Rect2(note.position + Vector2(3.0, 3.0), note.size), Tone.NIGHT_0)
	ink.box(note, Metal.MASKING)
	ink.text_block(ArtFonts.hand(), note.position + Vector2(9.0, 19.0), _note, RackNotes.FONT_SIZE,
			Metal.PEN, RackNotes.WIDTH, 19.0)
	ink.upright()


func _brackets(ink: Ink, room: Rect2, color: Color) -> void:
	var arm: float = 18.0
	for corner: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2.ONE]:
		var at: Vector2 = room.position + room.size * corner
		var way: Vector2 = Vector2.ONE - corner * 2.0
		ink.box(Rect2(minf(at.x, at.x + way.x * arm), at.y - 2.0, arm, 4.0), color)
		ink.box(Rect2(at.x - 2.0, minf(at.y, at.y + way.y * arm), 4.0, arm), color)


func _tip(machine: Machine, label: RackLabel) -> String:
	var lines: PackedStringArray = PackedStringArray(["%s: %s" % [machine.name, label.job]])
	if label.is_hot:
		lines.append("It is too hot, so it works at %s speed." % label.slower)
	elif not machine.is_on and machine.load_watts > machine.supply_watts:
		lines.append("The power supply gives %d W, but this PC needs %d W at work." % [
			roundi(machine.supply_watts), roundi(machine.load_watts)])
	lines.append("%s TFLOPS, %s GB of card memory, models up to %s" % [
		UiKit.number(machine.speed_tflops), UiKit.number(machine.memory_gb),
		PartFacts.model_text(machine.memory_gb)])
	lines.append("%d W at work, %d W with no job, from a supply of %d W" % [
		roundi(machine.load_watts), roundi(machine.load_watts * Machine.IDLE_SHARE),
		roundi(machine.supply_watts)])
	for part: Part in machine.build.all_parts():
		lines.append("%s: %s" % [PartFacts.NAMES[part.type], part.name])
	return "\n".join(lines)


## An ink that draws at a different place, also after a tilt.
class Shifted:
	extends Ink
	var _move: Transform2D

	func _init(target: CanvasItem, move: Transform2D) -> void:
		super(target)
		_move = move

	func tilt(center: Vector2, degrees: float) -> void:
		var turn: Transform2D = Transform2D(deg_to_rad(degrees), Vector2.ZERO)
		item.draw_set_transform_matrix(
				_move * Transform2D(turn.x, turn.y, center - turn * center))

	func upright() -> void:
		item.draw_set_transform_matrix(_move)
