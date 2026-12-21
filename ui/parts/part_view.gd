class_name PartView
extends Control
## The picture of one part. The code draws it from the specifications of the part.
##
## With `px_per_mm` more than 0, the picture has the scale of the real part, so a card of
## 267 mm is longer than a card of 229 mm. With `px_per_mm` 0, the picture fills the control.
## The states are: normal, `hovered`, `selected`, `powered`, and `refused`.

## The space around the picture for the outline of a state, in pixels.
const PAD: float = 10.0
## The turns in one second of a fan at full speed. A larger value looks slow or turns back.
const FAN_TURNS: float = 2.2
const BOARD_SIZES: Dictionary[String, Vector2] = {
	"EATX": Vector2(330.0, 305.0), "ATX": Vector2(244.0, 305.0),
	"mATX": Vector2(244.0, 244.0), "ITX": Vector2(170.0, 170.0),
}
const STICK: Vector2 = Vector2(133.35, 31.0)
const STICK_GAP: float = 7.0
const CARD_HEIGHT: float = 120.0
## The distance from the bracket of a card to its first contact.
const CARD_CONTACT: float = 44.0

var part: Part:
	set(value):
		part = value
		_make_movers()
		update_minimum_size()
		_refresh()

## The speed of the fans, from 0 to 1. The fans turn only with `powered`.
var fan_speed: float = 0.0:
	set(value):
		fan_speed = clampf(value, 0.0, 1.0)
		set_process(true)

## The work of the part, from 0 to 1. The lights show it.
var load: float = 0.0:
	set(value):
		var new_load: float = clampf(value, 0.0, 1.0)
		if new_load != load:
			load = new_load
			_relight()

var powered: bool = false:
	set(value):
		powered = value
		set_process(true)

## The pointer is on the part. The control sets this itself, and a screen can set it.
var hovered: bool = false:
	set(value):
		hovered = value
		queue_redraw()

var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

## The part does not fit where the player put it.
var refused: bool = false:
	set(value):
		refused = value
		queue_redraw()

## Pixels for each millimeter at 1280 x 720. The value 0 fits the picture to the control.
var px_per_mm: float = 0.0:
	set(value):
		px_per_mm = maxf(value, 0.0)
		update_minimum_size()
		_refresh()

## The speed of the game clock. With 0, the game is in a pause and the fans do not turn.
## Above 1, the fans look less clear, as in a time-lapse.
var clock_speed: float = 1.0:
	set(value):
		clock_speed = maxf(value, 0.0)
		_move()
		set_process(true)

## With false, a part with power keeps its lights off. Use it to start the fans first.
var lit: bool = true:
	set(value):
		lit = value
		set_process(true)

## The seconds that a fan needs from no speed to full speed, or back.
var spin_seconds: float = 1.6

## The lights. They change with the power and the load, and the body does not.
var _live: Control
## The parent of the nodes that move. Each node draws one time and then only moves.
var _movers: Control
## One node for each fan that shows its blades. It turns.
var _fans: Array[Node2D] = []
var _fan_places: Array[Vector3] = []
var _fan_blades: int = 9
## One node for each fan that shows its side. Its blades move down.
var _belts: Array[Node2D] = []
var _belt_places: Array[Rect2] = []
## One node for each fan that shows a disc in place of fast blades.
var _blurs: Array[Node2D] = []
## The scale of the last drawing, for the nodes that move.
var _scale: float = 1.0
var _angle: float = 0.0
var _spin: float = 0.0
var _lit: float = 0.0
var _time: float = 0.0


func _init() -> void:
	_movers = Control.new()
	_movers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_movers, false, Node.INTERNAL_MODE_FRONT)
	_live = Control.new()
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live.draw.connect(_draw_live)
	add_child(_live, false, Node.INTERNAL_MODE_FRONT)
	mouse_entered.connect(func() -> void: hovered = true)
	mouse_exited.connect(func() -> void: hovered = false)
	set_process(false)


## The size of the real part in millimeters, as the picture shows it.
static func size_mm(of: Part) -> Vector2:
	if of == null:
		return Vector2(60.0, 60.0)
	match of.type:
		"gpu":
			return Vector2(maxf(of.num("length_mm"), 130.0), CARD_HEIGHT)
		"cpu":
			return Vector2(40.0, 40.0)
		"motherboard":
			return BOARD_SIZES.get(of.text("form"), BOARD_SIZES["ATX"])
		"cooler":
			var height: float = clampf(of.num("height_mm"), 60.0, 220.0)
			return Vector2(clampf(height - 38.0, 40.0, 120.0) + 14.0, height)
		"memory":
			var sticks: float = clampf(of.num("sticks"), 1.0, 8.0)
			return Vector2(STICK.x, sticks * STICK.y + (sticks - 1.0) * STICK_GAP)
		"storage":
			return Vector2(100.0, 70.0)
		"psu":
			return Vector2(_supply_depth(of) + 26.0, 86.0)
		"case":
			var board: Vector2 = _case_board(of)
			return Vector2(maxf(of.num("gpu_max_mm") + 96.0, board.x + 140.0), board.y + 146.0)
	return Vector2(60.0, 60.0)


## The places for other parts on a case or a motherboard, in millimeters from its top left.
## The top left corner of a part goes on the top left corner of its place.
## A case has `motherboard`, `psu`, and `storage`. A motherboard has `cpu`, `cooler`,
## `memory`, and `gpu_0`, `gpu_1`, and so on for each slot.
static func slots_mm(of: Part) -> Dictionary[String, Rect2]:
	var slots: Dictionary[String, Rect2] = {}
	if of == null:
		return slots
	if of.type == "case":
		var size: Vector2 = size_mm(of)
		var floor_y: float = size.y - 116.0
		slots["motherboard"] = Rect2(Vector2(26.0, 22.0), _case_board(of))
		slots["psu"] = Rect2(14.0, floor_y + 8.0, 206.0, 86.0)
		slots["storage"] = Rect2(size.x - 132.0, floor_y + 16.0, 100.0, 70.0)
	elif of.type == "motherboard":
		var size: Vector2 = size_mm(of)
		var socket: Vector2 = _board_socket(of)
		var count: float = float(_board_memory(of))
		slots["cpu"] = Rect2(socket - Vector2(20.0, 20.0), Vector2(40.0, 40.0))
		slots["cooler"] = Rect2(socket - Vector2(67.0, 90.0), Vector2(134.0, 180.0))
		slots["memory"] = Rect2(_board_memory_x(of), 22.0, count * 9.5, 142.0)
		for index: int in _board_slots(of):
			slots["gpu_%d" % index] = Rect2(
					38.0 - CARD_CONTACT, _board_slot_y(of, index) + 7.5 - 112.0,
					size.x + 90.0, CARD_HEIGHT)
	return slots


func _get_minimum_size() -> Vector2:
	if px_per_mm <= 0.0 or part == null:
		return Vector2.ZERO
	return size_mm(part) * px_per_mm + Vector2(PAD, PAD) * 2.0


func _process(delta: float) -> void:
	var lit_goal: float = 1.0 if powered and lit else 0.0
	var spin_goal: float = fan_speed if powered and _has_movers() else 0.0
	var lit_now: float = move_toward(_lit, lit_goal, delta * 3.0)
	var spin: float = move_toward(_spin, spin_goal, delta / maxf(spin_seconds, 0.01))
	var changes: bool = spin != _spin
	# The light of a drive goes on and off while the drive works.
	var blinks: bool = (
			powered and lit and load > 0.0 and clock_speed > 0.0 and part != null
			and part.type == "storage")
	if lit_now != _lit or blinks:
		_live.queue_redraw()
	_lit = lit_now
	_spin = spin
	_time += delta * minf(clock_speed, 2.0)
	var rate: float = _turn_rate(changes)
	if _spin > 0.0 and rate > 0.0:
		_angle = fmod(_angle + _spin * rate * FAN_TURNS * TAU * delta, TAU)
	if changes or (_spin > 0.0 and rate > 0.0):
		_move()
	var still: bool = _spin == 0.0 or rate == 0.0
	if _lit == lit_goal and _spin == spin_goal and still and not blinks:
		set_process(false)


## Ends each change at once: the lights and the fans are as the properties say.
func settle() -> void:
	_lit = 1.0 if powered and lit else 0.0
	_spin = fan_speed if powered and _has_movers() else 0.0
	_relight()
	_move()


## Turns the lights off at once, as when the power goes away. The fans turn down.
func go_dark() -> void:
	_lit = 0.0
	_relight()


## The lights now, from 0 for off to 1 for on.
func light_level() -> float:
	return _lit


## The speed of the fans now, from 0 to 1. It follows `fan_speed` in `spin_seconds`.
func fan_spin() -> float:
	return _spin


## The angle of the fans now, in radians.
func fan_angle() -> float:
	return _angle


## How much a disc replaces the blades, from 0 to 1. A faster clock gives more.
func fan_blur() -> float:
	if clock_speed <= 1.0:
		return 0.0
	return _spin * clampf(log(clock_speed) / log(30.0), 0.0, 1.0)


## The turns of a fan for each turn at normal speed. A fan that changes its speed always
## turns, so that a start or a stop shows in a pause.
func _turn_rate(changes: bool) -> float:
	var rate: float = clock_speed
	if clock_speed > 1.0:
		# A fan that turns faster than this looks slow or turns back on the screen.
		rate = minf(1.0 + 0.12 * log(clock_speed) / log(2.0), 1.35)
	return maxf(rate, 1.0) if changes else rate


func _has_movers() -> bool:
	return not _fans.is_empty() or not _belts.is_empty()


## Makes one node for each fan of the part. The nodes get their places in `_draw`.
func _make_movers() -> void:
	for child: Node in _movers.get_children():
		_movers.remove_child(child)
		child.queue_free()
	_fans.clear()
	_belts.clear()
	_blurs.clear()
	_fan_places.clear()
	_belt_places.clear()
	if part == null:
		return
	match part.type:
		"gpu":
			_fan_places = _card_fans(part)
			_fan_blades = 9
		"cooler":
			_fan_places = [_cooler_fan(part)]
			_fan_blades = 7
		"case":
			_belt_places = _case_fans(part)
	for index: int in _fan_places.size():
		var fan: Node2D = Node2D.new()
		fan.draw.connect(_draw_fan.bind(index))
		_movers.add_child(fan)
		_fans.append(fan)
		var blur: Node2D = Node2D.new()
		blur.draw.connect(_draw_blur.bind(index))
		_movers.add_child(blur)
		_blurs.append(blur)
	for index: int in _belt_places.size():
		var window: Control = Control.new()
		window.clip_contents = true
		window.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_movers.add_child(window)
		var belt: Node2D = Node2D.new()
		belt.draw.connect(_draw_belt.bind(index))
		window.add_child(belt)
		_belts.append(belt)


## Puts the nodes that move on their places in the picture.
func _place_movers(pen: PartPen) -> void:
	_scale = pen.scale
	for index: int in _fans.size():
		_fans[index].position = pen.px(Vector2(_fan_places[index].x, _fan_places[index].y))
		_fans[index].queue_redraw()
		_blurs[index].position = _fans[index].position
		_blurs[index].queue_redraw()
	for index: int in _belts.size():
		var window: Control = _belts[index].get_parent() as Control
		var place: Rect2 = _belt_places[index].grow(-1.0)
		window.position = pen.px(place.position)
		window.size = place.size * pen.scale
		_belts[index].queue_redraw()
	_move()


## Turns the fans to the angle of this frame. Fast blades are less clear.
func _move() -> void:
	var blur: float = fan_blur()
	var clear: Color = Color(1.0, 1.0, 1.0, 1.0 - 0.45 * _spin - 0.4 * blur)
	for fan: Node2D in _fans:
		fan.rotation = _angle
		fan.modulate = clear
	for disc: Node2D in _blurs:
		disc.modulate = Color(1.0, 1.0, 1.0, blur)
	for index: int in _belts.size():
		var pitch: float = _belt_pitch(index) * _scale
		_belts[index].position.y = fposmod(_angle / TAU * 3.0, 1.0) * pitch - pitch
		_belts[index].modulate = clear


func _draw_fan(index: int) -> void:
	var pen: PartPen = PartPen.new(_fans[index], Vector2.ZERO, _scale)
	pen.fan_blades(Vector2.ZERO, _fan_places[index].z, _fan_blades)


func _draw_blur(index: int) -> void:
	var pen: PartPen = PartPen.new(_blurs[index], Vector2.ZERO, _scale)
	pen.fan_blur(Vector2.ZERO, _fan_places[index].z)


## The distance between two blades of a fan that shows its side.
func _belt_pitch(index: int) -> float:
	return _belt_places[index].size.y / 7.0


## The blades of a fan that shows its side. The node moves down by one blade and starts again.
func _draw_belt(index: int) -> void:
	var pen: PartPen = PartPen.new(_belts[index], Vector2.ZERO, _scale)
	var place: Rect2 = _belt_places[index]
	var pitch: float = _belt_pitch(index)
	for blade: int in 9:
		var y: float = float(blade) * pitch
		pen.line(
				Vector2(1.5, y - 4.0), Vector2(place.size.x - 3.5, y + 4.0), Palette.STEEL_EDGE,
				1.6)


func _draw() -> void:
	if part == null:
		return
	var pen: PartPen = _pen(self)
	_place_movers(pen)
	match part.type:
		"gpu":
			_draw_gpu(pen)
		"cpu":
			_draw_cpu(pen)
		"motherboard":
			_draw_motherboard(pen)
		"cooler":
			_draw_cooler(pen)
		"memory":
			_draw_memory(pen)
		"storage":
			_draw_storage(pen)
		"psu":
			_draw_psu(pen)
		"case":
			_draw_case(pen)
		_:
			pen.box(Rect2(Vector2.ZERO, size_mm(part)), 4.0, Palette.STEEL_HIGH, Palette.STEEL)
	_draw_state(pen)


func _draw_live() -> void:
	if part == null:
		return
	var pen: PartPen = _pen(_live)
	match part.type:
		"gpu":
			_live_gpu(pen)
		"cpu":
			_live_cpu(pen)
		"motherboard":
			_live_motherboard(pen)
		"cooler":
			_live_cooler(pen)
		"memory":
			_live_memory(pen)
		"storage":
			_live_storage(pen)
		"psu":
			_live_psu(pen)
		"case":
			_live_case(pen)


## Draws the body and the lights again. Only a new part or a new size needs this.
func _refresh() -> void:
	queue_redraw()
	_relight()


## Draws only the lights again. The body does not change with the power or the load.
func _relight() -> void:
	if _live != null:
		_live.queue_redraw()
	set_process(true)


## A pen with the part in the center of the control.
func _pen(target: CanvasItem) -> PartPen:
	var real: Vector2 = size_mm(part)
	var scale_now: float = px_per_mm
	if scale_now <= 0.0:
		var room: Vector2 = (size - Vector2(PAD, PAD) * 2.0).max(Vector2.ONE)
		scale_now = minf(room.x / real.x, room.y / real.y)
	return PartPen.new(target, ((size - real * scale_now) / 2.0).round(), scale_now)


## The level of a light that shows the load. It is 0 with no power.
func _level() -> float:
	return _lit * (0.55 + 0.45 * load)


# ---------------------------------------------------------------- states

func _draw_state(pen: PartPen) -> void:
	var bounds: Rect2 = Rect2(Vector2.ZERO, size_mm(part))
	var unit: float = 1.0 / pen.scale
	if refused:
		pen.box(bounds, 3.0 * unit, Palette.fade(Palette.BAD, 0.2))
		var step: float = 12.0 * unit
		var x: float = step
		while x < bounds.size.x + bounds.size.y:
			var from: Vector2 = Vector2(minf(x, bounds.size.x), maxf(0.0, x - bounds.size.x))
			var to: Vector2 = Vector2(maxf(0.0, x - bounds.size.y), minf(x, bounds.size.y))
			pen.line(from, to, Palette.fade(Palette.BAD, 0.35), 1.5 * unit)
			x += step
		_outline(pen, 5.0, Palette.fade(Palette.BAD, 0.3), 5.0)
		_outline(pen, 5.0, Palette.BAD, 2.0)
	elif selected:
		_outline(pen, 5.0, Palette.fade(Palette.AMBER, 0.14), 9.0)
		_outline(pen, 5.0, Palette.fade(Palette.AMBER, 0.28), 5.0)
		_outline(pen, 5.0, Palette.AMBER, 2.0)
	elif hovered:
		_outline(pen, 5.0, Palette.fade(Palette.AMBER_HIGH, 0.2), 4.0)
		_outline(pen, 5.0, Palette.fade(Palette.AMBER_HIGH, 0.9), 1.25)


## An outline around the part. `grow` and `thick` are in pixels.
func _outline(pen: PartPen, grow: float, color: Color, thick: float) -> void:
	var unit: float = 1.0 / pen.scale
	var bounds: Rect2 = Rect2(Vector2.ZERO, size_mm(part)).grow(grow * unit)
	pen.frame(bounds, 6.0 * unit, color, thick * unit)


# ---------------------------------------------------------------- graphics card

## The center and the radius of each fan of a card: x, y, radius.
static func _card_fans(of: Part) -> Array[Vector3]:
	var length: float = size_mm(of).x
	var count: int = clampi(int(of.num("fans")), 0, 4)
	var fans: Array[Vector3] = []
	var left: float = 12.0
	var right: float = length - 7.0
	if count == 1:
		# One fan at the far end blows air through the fins.
		fans.append(Vector3(right - 40.0, 54.0, 36.0))
	elif count > 1:
		var gap: float = 6.0
		var radius: float = minf(40.0, (right - left - gap * float(count - 1)) / float(count * 2))
		var used: float = radius * float(count * 2) + gap * float(count - 1)
		var start: float = left + (right - left - used) / 2.0
		for index: int in count:
			fans.append(
					Vector3(start + radius + float(index) * (radius * 2.0 + gap), 54.0, radius))
	return fans


## The number of power sockets on a card. A card that uses more power has more.
static func _card_plugs(of: Part) -> int:
	if of.watts <= 75.0:
		return 0
	return 1 if of.watts <= 225.0 else (2 if of.watts <= 375.0 else 3)


func _draw_gpu(pen: PartPen) -> void:
	var length: float = size_mm(part).x
	var trim: Color = Palette.trim(part.id)
	var fans: Array[Vector3] = _card_fans(part)
	# The board and its gold contacts.
	pen.box(Rect2(3.0, 94.0, length - 6.0, 11.0), 1.0, Palette.BOARD_HIGH, Palette.BOARD)
	for contact: Rect2 in [
			Rect2(CARD_CONTACT, 104.0, 11.0, 8.0), Rect2(CARD_CONTACT + 14.0, 104.0, 71.0, 8.0)]:
		pen.box(contact, 0.6, Palette.GOLD, Palette.GOLD_LOW)
		if pen.detail:
			pen.columns(
					contact.grow_individual(0.0, -1.0, 0.0, 0.0), 2.0,
					Palette.fade(Palette.BOARD, 0.55))
	# The power sockets on the top side.
	for index: int in _card_plugs(part):
		var socket: Rect2 = Rect2(length - 34.0 - float(index) * 21.0, 3.0, 18.0, 7.0)
		pen.box(socket, 1.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
		if pen.detail:
			pen.columns(socket.grow(-1.5), 4.0, Palette.GOLD_LOW)
	# The cover.
	var cover: Rect2 = Rect2(5.0, 8.0, length - 5.0, 92.0)
	pen.box(cover, 6.0, Palette.STEEL_HIGH, Palette.STEEL_DARK)
	if fans.size() <= 1:
		# The fins show through a window in the cover.
		var end: float = fans[0].x - fans[0].z - 9.0 if fans.size() == 1 else length - 14.0
		var window: Rect2 = Rect2(18.0, 24.0, end - 18.0, 60.0)
		if window.size.x > 16.0:
			pen.box(window, 3.0, Palette.PLASTIC, Palette.STEEL_DARK)
			pen.columns(window.grow(-2.0), 3.2, Palette.ALU, 1.1)
			pen.frame(window, 3.0, Palette.STEEL_EDGE)
	else:
		# Lines on the cover between the fans.
		for index: int in fans.size() - 1:
			var x: float = (fans[index].x + fans[index + 1].x) / 2.0
			pen.shape(PackedVector2Array([
				Vector2(x - 5.0, 8.5), Vector2(x + 5.0, 8.5),
				Vector2(x + 1.2, 30.0), Vector2(x - 1.2, 30.0),
			]), Palette.STEEL_DARK)
			pen.shape(PackedVector2Array([
				Vector2(x - 5.0, 99.5), Vector2(x + 5.0, 99.5),
				Vector2(x + 1.2, 78.0), Vector2(x - 1.2, 78.0),
			]), Palette.STEEL_DARK)
	for fan: Vector3 in fans:
		pen.fan_well(Vector2(fan.x, fan.y), fan.z)
	# The trim: two marks in the color of this card, and a line along the bottom.
	var corner: float = length - 12.0
	for index: int in 2:
		var x: float = corner - float(index) * 6.5
		pen.shape(PackedVector2Array([
			Vector2(x - 4.0, 11.0), Vector2(x, 11.0),
			Vector2(x - 4.5, 19.0), Vector2(x - 8.5, 19.0),
		]), trim)
	pen.line(Vector2(12.0, 97.2), Vector2(length - 8.0, 97.2), Palette.fade(trim, 0.85), 1.2)
	pen.frame(cover, 6.0, Palette.STEEL_EDGE)
	pen.text(Vector2(28.0, 16.5), "%d GB" % int(part.num("vram_gb")), 6.0, Palette.ALU_HIGH)
	# The bracket goes on the back of the case.
	pen.box(Rect2(0.0, 0.0, 3.4, CARD_HEIGHT), 0.6, Palette.ALU_HIGH, Palette.ALU_LOW)
	pen.box(Rect2(0.0, 0.0, 12.0, 3.2), 0.6, Palette.ALU_HIGH, Palette.ALU)


func _live_gpu(pen: PartPen) -> void:
	var length: float = size_mm(part).x
	var color: Color = Palette.load_color(load)
	for fan: Vector3 in _card_fans(part):
		var center: Vector2 = Vector2(fan.x, fan.y)
		pen.glow(center, fan.z * 1.3, color, 0.4 * _level())
		pen.fan_hub(center, fan.z, Palette.mix(Palette.STEEL_EDGE, color, _lit))
		pen.glow(center, fan.z * 0.5, color, 0.5 * _level())
	# The light bar on the top side shows the load.
	var bar: Rect2 = Rect2(length * 0.5 - 26.0, 9.6, 52.0, 2.0)
	pen.box(bar, 1.0, Palette.mix(Palette.PLASTIC, color, _level()))
	pen.glow(bar.get_center(), 36.0, color, 0.75 * _level())


# ---------------------------------------------------------------- processor

## One box for each core, on the metal lid.
static func _core_cells(of: Part) -> Array[Rect2]:
	var count: int = clampi(int(of.num("cores")), 1, 64)
	var across: int = ceili(sqrt(float(count)))
	var down: int = ceili(float(count) / float(across))
	var pitch: float = 21.0 / float(maxi(across, down))
	var start: Vector2 = Vector2(20.0, 20.0) - Vector2(float(across), float(down)) * pitch / 2.0
	var cells: Array[Rect2] = []
	for index: int in count:
		var at: Vector2 = start + Vector2(float(index % across), float(index / across)) * pitch
		cells.append(Rect2(at, Vector2(pitch, pitch)).grow(-pitch * 0.14))
	return cells


func _draw_cpu(pen: PartPen) -> void:
	var body: Rect2 = Rect2(0.0, 0.0, 40.0, 40.0)
	pen.box(body, 1.6, Palette.BOARD_LINE, Palette.BOARD_HIGH)
	pen.frame(body, 1.6, Palette.GOLD_LOW)
	pen.shape(
			PackedVector2Array([Vector2(1.4, 38.6), Vector2(7.5, 38.6), Vector2(1.4, 32.5)]),
			Palette.GOLD)
	var lid: Rect2 = Rect2(4.0, 4.0, 32.0, 32.0)
	pen.box(lid, 4.5, Palette.ALU_HIGH, Palette.ALU)
	pen.frame(lid, 4.5, Palette.ALU_LOW)
	for cell: Rect2 in _core_cells(part):
		pen.box(cell, 0.8, Palette.fade(Palette.ALU_LOW, 0.75))
	pen.box(Rect2(14.0, 32.4, 12.0, 1.6), 0.8, Palette.trim(part.id))


func _live_cpu(pen: PartPen) -> void:
	if _lit <= 0.0:
		return
	var cells: Array[Rect2] = _core_cells(part)
	var busy: int = ceili(load * float(cells.size()))
	var color: Color = Palette.load_color(load)
	pen.glow(Vector2(20.0, 20.0), 30.0, color, 0.4 * _level())
	for index: int in cells.size():
		var level: float = _lit if index < busy else 0.3 * _lit
		pen.box(
				cells[index], 0.8, Palette.fade(color if index < busy else Palette.CYAN_LOW, level))


# ---------------------------------------------------------------- motherboard

static func _board_memory(of: Part) -> int:
	return clampi(int(of.num("memory_slots")), 1, 8)


static func _board_memory_x(of: Part) -> float:
	return size_mm(of).x - 26.0 - float(_board_memory(of)) * 9.5


static func _board_socket(of: Part) -> Vector2:
	var x: float = clampf((32.0 + _board_memory_x(of)) / 2.0, 72.0, size_mm(of).x - 45.0)
	return Vector2(x, 88.0)


static func _board_slots(of: Part) -> int:
	return clampi(int(of.num("pcie_slots")), 0, 7)


## The top of one long slot. Cards are two slots high, so the slots are far apart if they fit.
static func _board_slot_y(of: Part, index: int) -> float:
	var height: float = size_mm(of).y
	var first: float = minf(168.0, height - 22.0)
	var wide: bool = first + float(_board_slots(of) - 1) * 40.64 <= height - 14.0
	return first + float(index) * (40.64 if wide else 20.32)


## The screw holes of a board of one size.
static func _board_holes(board: Vector2) -> PackedVector2Array:
	var rows: Array[float] = [10.0, board.y - 10.0]
	if board.y > 250.0:
		rows.append(165.0)
	var holes: PackedVector2Array = PackedVector2Array()
	for y: float in rows:
		for x: float in [8.0, board.x * 0.5, board.x - 8.0]:
			holes.append(Vector2(x, y))
	return holes


func _draw_motherboard(pen: PartPen) -> void:
	var board: Vector2 = size_mm(part)
	var trim: Color = Palette.trim(part.id)
	var socket: Vector2 = _board_socket(part)
	var memory_x: float = _board_memory_x(part)
	var first: float = _board_slot_y(part, 0)
	var body: Rect2 = Rect2(Vector2.ZERO, board)
	pen.box(body, 3.0, Palette.BOARD_HIGH, Palette.BOARD)
	if pen.detail:
		# Copper lines from the socket to the memory and to the first slot.
		var copper: Color = Palette.fade(Palette.BOARD_LINE, 0.8)
		for index: int in 9:
			var y: float = socket.y - 24.0 + float(index) * 6.0
			pen.line(Vector2(socket.x + 41.0, y), Vector2(memory_x - 3.0, y), copper)
		for index: int in 8:
			var x: float = socket.x - 21.0 + float(index) * 6.0
			pen.path(PackedVector2Array([
				Vector2(x, socket.y + 41.0), Vector2(x, first - 16.0),
				Vector2(x - 9.0, first - 6.0),
			]), copper, 0.0)
	for hole: Vector2 in _board_holes(board):
		pen.disc(hole, 3.4, Palette.GOLD_LOW)
		pen.disc(hole, 1.9, Palette.PLASTIC)

	# The cover of the back sockets, and the fins above the processor.
	var cover: Rect2 = Rect2(0.0, 10.0, 30.0, minf(128.0, board.y - 30.0))
	pen.box(cover, 2.0, Palette.STEEL_HIGH, Palette.STEEL_DARK)
	pen.frame(cover, 2.0, Palette.STEEL_EDGE)
	if pen.detail:
		for index: int in 6:
			pen.box(Rect2(3.0, 18.0 + float(index) * 19.0, 9.0, 12.0), 1.0, Palette.PLASTIC)
	var fins: Rect2 = Rect2(36.0, 9.0, socket.x + 39.0 - 36.0, 24.0)
	pen.box(fins, 2.0, Palette.STEEL_EDGE, Palette.STEEL)
	pen.columns(fins.grow(-2.0), 3.6, Palette.STEEL_DARK, 0.9)
	pen.box(Rect2(fins.end.x - 26.0, 2.0, 20.0, 6.0), 1.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)

	# The socket of the processor.
	var keep: Rect2 = Rect2(socket - Vector2(39.0, 39.0), Vector2(78.0, 78.0))
	pen.frame(keep, 3.0, Palette.STEEL_EDGE, 1.2)
	for corner: Vector2 in [
			keep.position, Vector2(keep.end.x, keep.position.y), keep.end,
			Vector2(keep.position.x, keep.end.y)]:
		pen.disc(corner, 3.2, Palette.ALU)
		pen.disc(corner, 1.5, Palette.STEEL_DARK)
	var seat: Rect2 = Rect2(socket - Vector2(23.0, 23.0), Vector2(46.0, 46.0))
	pen.box(seat, 2.0, Palette.PAPER, Palette.PAPER_LOW)
	if pen.detail:
		pen.dots(seat.grow(-3.5), 3.4, 0.55, Palette.fade(Palette.INK, 0.6))
	pen.box(Rect2(socket - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), 1.0, Palette.PAPER_LOW)
	pen.line(socket + Vector2(27.0, -24.0), socket + Vector2(27.0, 22.0), Palette.ALU_HIGH, 1.3)
	pen.disc(socket + Vector2(27.0, 24.0), 2.0, Palette.ALU_HIGH)
	if pen.detail:
		pen.text(
				socket + Vector2(0.0, 46.0), part.text("socket"), 3.6,
				Palette.fade(Palette.PAPER, 0.6))
		for index: int in 7:
			var at: Vector2 = Vector2(socket.x - 48.0, socket.y - 30.0 + float(index) * 10.0)
			pen.disc(at, 3.0, Palette.ALU)
			pen.ring(at, 3.0, Palette.ALU_LOW)

	# The memory slots.
	for index: int in _board_memory(part):
		var slot: Rect2 = Rect2(memory_x + float(index) * 9.5, 22.0, 6.4, 142.0)
		var dark: bool = index % 2 == 0
		pen.box(
				slot, 1.0, Palette.PLASTIC_HIGH if dark else Palette.ALU_LOW,
				Palette.PLASTIC if dark else Palette.STEEL_HIGH)
		pen.line(
				Vector2(slot.get_center().x, 31.0), Vector2(slot.get_center().x, 155.0),
				Palette.fade(Palette.GOLD_LOW, 0.8))
		pen.box(Rect2(slot.position.x - 0.6, 20.0, 7.6, 8.0), 1.0, Palette.PAPER_LOW)
		pen.box(Rect2(slot.position.x - 0.6, 158.0, 7.6, 8.0), 1.0, Palette.PAPER_LOW)
	if pen.detail:
		var middle: float = memory_x + float(_board_memory(part)) * 9.5 / 2.0 - 1.5
		pen.text(
				Vector2(middle, 173.0), "DDR%d" % int(part.num("ddr")), 3.2,
				Palette.fade(Palette.PAPER, 0.6))
	# The main power socket.
	var power: Rect2 = Rect2(board.x - 14.0, 62.0, 10.0, 54.0)
	pen.box(power, 1.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
	if pen.detail:
		pen.dots(power.grow(-0.8), 4.3, 1.0, Palette.GOLD_LOW)

	# The long slots for cards.
	for index: int in _board_slots(part):
		var y: float = _board_slot_y(part, index)
		var slot: Rect2 = Rect2(38.0, y, 90.0, 7.5)
		pen.box(slot.grow(1.0), 1.4, Palette.ALU, Palette.ALU_LOW)
		pen.box(slot, 1.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
		pen.line(Vector2(40.0, y + 3.75), Vector2(48.5, y + 3.75), Palette.GOLD_LOW)
		pen.line(Vector2(52.0, y + 3.75), Vector2(124.0, y + 3.75), Palette.GOLD_LOW)
		pen.box(Rect2(126.0, y - 1.0, 6.0, 9.5), 1.0, Palette.PAPER_LOW)
	if board.y > 250.0:
		# A cover for a small drive, the chip under its fins, the drive sockets, and the battery.
		var plate: Rect2 = Rect2(40.0, first + 17.0, 84.0, 10.0)
		pen.box(plate, 2.0, Palette.STEEL_EDGE, Palette.STEEL)
		pen.screw(Vector2(plate.end.x - 5.0, plate.get_center().y), 2.0)
		var chip: Rect2 = Rect2(board.x - 92.0, first + 14.0, 60.0, 52.0)
		pen.box(chip, 3.0, Palette.STEEL_HIGH, Palette.STEEL_DARK)
		pen.shape(PackedVector2Array([
			chip.position + Vector2(8.0, 0.4), chip.position + Vector2(22.0, 0.4),
			chip.position + Vector2(0.4, 22.0), chip.position + Vector2(0.4, 8.0),
		]), trim)
		pen.frame(chip, 3.0, Palette.STEEL_EDGE)
		for index: int in 3:
			pen.box(
					Rect2(board.x - 13.0, first + 22.0 + float(index) * 17.0, 10.0, 13.0), 1.0,
					Palette.PLASTIC_HIGH, Palette.PLASTIC)
		var cell: Vector2 = Vector2(board.x - 66.0, first + 88.0)
		pen.disc(cell, 10.0, Palette.ALU_LOW)
		pen.disc(cell, 8.6, Palette.ALU_HIGH)
		pen.ring(cell, 5.0, Palette.ALU)
	if pen.detail:
		pen.columns(Rect2(60.0, board.y - 7.5, board.x - 110.0, 3.0), 2.6, Palette.GOLD_LOW, 0.9)
		for index: int in 4:
			pen.disc(Vector2(12.0 + float(index) * 8.0, board.y - 24.0), 3.0, Palette.GOLD)
		pen.line(
				Vector2(4.0, board.y - 36.0), Vector2(46.0, board.y - 36.0),
				Palette.fade(trim, 0.8))
		pen.line(
				Vector2(46.0, board.y - 36.0), Vector2(46.0, board.y - 4.0),
				Palette.fade(trim, 0.8))
	pen.frame(body, 3.0, Palette.BOARD_LINE)


func _live_motherboard(pen: PartPen) -> void:
	var board: Vector2 = size_mm(part)
	var color: Color = Palette.load_color(load)
	# A light line on the cover of the back sockets.
	var from: Vector2 = Vector2(26.0, 16.0)
	var to: Vector2 = Vector2(26.0, minf(132.0, board.y - 36.0))
	pen.line(from, to, Palette.mix(Palette.PLASTIC, color, _level()), 2.0)
	pen.glow((from + to) / 2.0, 60.0, color, 0.45 * _level())
	# Four small lights next to the main power socket. More lights mean more load.
	var busy: int = 1 + roundi(load * 3.0)
	for index: int in 4:
		var on: bool = index < busy
		pen.lamp(
				Vector2(board.x - 20.0, 122.0 + float(index) * 5.5), 1.4, color,
				_lit if on else 0.0)
	if board.y > 250.0:
		var first: float = _board_slot_y(part, 0)
		pen.lamp(Vector2(board.x - 40.0, first + 58.0), 1.6, Palette.CYAN, _lit)


# ---------------------------------------------------------------- cooler

## The center and the radius of the fan of a cooler: x, y, radius.
static func _cooler_fan(of: Part) -> Vector3:
	var real: Vector2 = size_mm(of)
	var side: float = real.x - 14.0
	var stack: float = real.y - 36.0
	return Vector3(real.x / 2.0, 2.0 + maxf(stack, side) / 2.0, side / 2.0 - 4.0)


func _draw_cooler(pen: PartPen) -> void:
	var real: Vector2 = size_mm(part)
	var middle: float = real.x / 2.0
	var fan: Vector3 = _cooler_fan(part)
	var side: float = real.x - 14.0
	# The heat pipes go from the fins down to the plate on the processor.
	for offset: float in [-27.0, -9.0, 9.0, 27.0]:
		var reach: float = minf(absf(offset), middle - 12.0) * signf(offset)
		var pipe: PackedVector2Array = PackedVector2Array([
			Vector2(middle + reach, real.y - 40.0), Vector2(middle + reach, real.y - 22.0),
			Vector2(middle + reach * 0.5, real.y - 7.0),
		])
		pen.path(pipe, Palette.COPPER_LOW, 6.4)
		pen.path(pipe, Palette.COPPER, 4.2)
		pen.path(pipe, Palette.mix(Palette.COPPER, Palette.PAPER, 0.45), 1.0)
	# The fins.
	var stack: Rect2 = Rect2(0.0, 2.0, real.x, real.y - 36.0)
	pen.box(stack, 1.0, Palette.ALU_LOW, Palette.STEEL_HIGH)
	pen.rows(stack.grow_individual(-0.5, 0.0, -0.5, 0.0), 2.6, Palette.ALU, 1.0)
	pen.box(Rect2(0.0, 0.0, real.x, 4.0), 1.0, Palette.STEEL_EDGE, Palette.STEEL)
	# The plate and its bracket.
	pen.box(Rect2(middle - 36.0, real.y - 16.0, 72.0, 5.0), 1.0, Palette.STEEL_EDGE, Palette.STEEL)
	pen.screw(Vector2(middle - 31.0, real.y - 13.5), 2.6)
	pen.screw(Vector2(middle + 31.0, real.y - 13.5), 2.6)
	pen.box(
			Rect2(middle - 21.0, real.y - 11.0, 42.0, 11.0), 1.0, Palette.COPPER,
			Palette.COPPER_LOW)
	# The frame of the fan.
	var frame: Rect2 = Rect2(
			Vector2(fan.x, fan.y) - Vector2(side, side) / 2.0, Vector2(side, side))
	pen.box(frame, 8.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
	pen.frame(frame, 8.0, Palette.STEEL_EDGE)
	pen.fan_well(Vector2(fan.x, fan.y), fan.z)
	# The fins show through the fan.
	var y: float = fan.y - fan.z + 3.0
	while y < fan.y + fan.z - 1.0:
		var half: float = sqrt(maxf(fan.z * fan.z - (y - fan.y) * (y - fan.y), 0.0)) - 1.0
		pen.line(
				Vector2(fan.x - half, y), Vector2(fan.x + half, y), Palette.fade(Palette.ALU, 0.3))
		y += maxf(5.2, 2.5 / pen.scale)
	for corner: Vector2 in [
			Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		pen.screw(Vector2(fan.x, fan.y) + corner * (side / 2.0 - 6.5), 2.4)
	if pen.detail:
		for x: float in [frame.position.x + 1.5, frame.end.x - 1.5]:
			pen.line(
					Vector2(x, frame.position.y + 22.0), Vector2(x, frame.end.y - 22.0),
					Palette.ALU, 0.9)


func _live_cooler(pen: PartPen) -> void:
	var fan: Vector3 = _cooler_fan(part)
	var center: Vector2 = Vector2(fan.x, fan.y)
	var color: Color = Palette.load_color(load)
	pen.glow(center, fan.z * 1.25, color, 0.4 * _level())
	pen.fan_hub(center, fan.z, Palette.mix(Palette.trim(part.id), color, _lit))
	pen.glow(center, fan.z * 0.5, color, 0.5 * _level())


# ---------------------------------------------------------------- memory

## The place of the notch in the contacts, as a share of the length. Each type is different.
static func _notch(of: Part) -> float:
	match int(of.num("ddr")):
		3:
			return 0.4
		5:
			return 0.51
	return 0.535


func _draw_memory(pen: PartPen) -> void:
	var sticks: int = clampi(int(part.num("sticks")), 1, 8)
	var trim: Color = Palette.trim(part.id)
	var each: int = int(part.num("size_gb")) / sticks
	for index: int in sticks:
		var top: float = float(index) * (STICK.y + STICK_GAP)
		# The board and the gold contacts with one notch.
		pen.box(
				Rect2(0.0, top + 4.0, STICK.x, STICK.y - 4.0), 0.8, Palette.BOARD_HIGH,
				Palette.BOARD)
		var notch: float = STICK.x * _notch(part)
		for contact: Rect2 in [
			Rect2(3.0, top + 26.5, notch - 4.5, 4.5),
			Rect2(notch + 1.5, top + 26.5, STICK.x - notch - 4.5, 4.5),
		]:
			pen.box(contact, 0.4, Palette.GOLD, Palette.GOLD_LOW)
			if pen.detail:
				pen.columns(contact, 1.9, Palette.fade(Palette.BOARD, 0.5))
		# The metal cover, with teeth on its top side.
		var cover: Rect2 = Rect2(1.5, top + 3.0, STICK.x - 3.0, 21.0)
		var teeth: int = 13
		var pitch: float = cover.size.x / float(teeth)
		for tooth: int in teeth:
			pen.box(
					Rect2(cover.position.x + float(tooth) * pitch + 1.0, top, pitch - 2.0, 5.0),
					0.8, Palette.STEEL_EDGE, Palette.STEEL_HIGH)
		pen.box(cover, 1.5, Palette.STEEL_HIGH, Palette.STEEL_DARK)
		for mark: int in 3:
			var x: float = 40.0 + float(mark) * 7.0
			pen.shape(PackedVector2Array([
				Vector2(x + 6.0, top + 7.0), Vector2(x + 10.0, top + 7.0),
				Vector2(x + 4.0, top + 20.0), Vector2(x, top + 20.0),
			]), Palette.fade(trim, 1.0 - float(mark) * 0.3))
		pen.frame(cover, 1.5, Palette.STEEL_EDGE)
		pen.text(Vector2(21.0, top + 13.5), "DDR%d" % int(part.num("ddr")), 5.6, Palette.ALU_HIGH)
		var label: Rect2 = Rect2(STICK.x - 44.0, top + 6.5, 37.0, 14.0)
		pen.box(label, 1.2, Palette.PAPER, Palette.PAPER_LOW)
		pen.text(label.get_center(), "%d GB" % each, 6.4, Palette.INK)


func _live_memory(pen: PartPen) -> void:
	var sticks: int = clampi(int(part.num("sticks")), 1, 8)
	var color: Color = Palette.load_color(load)
	for index: int in sticks:
		var top: float = float(index) * (STICK.y + STICK_GAP)
		var bar: Rect2 = Rect2(4.0, top + 0.6, STICK.x - 8.0, 2.2)
		pen.box(bar, 1.0, Palette.fade(color, _level()))
		pen.glow(bar.get_center() + Vector2(0.0, 2.0), 50.0, color, 0.45 * _level())


# ---------------------------------------------------------------- storage

func _draw_storage(pen: PartPen) -> void:
	var trim: Color = Palette.trim(part.id)
	var body: Rect2 = Rect2(0.0, 0.0, 93.0, 70.0)
	# The socket for data and power, on the right side.
	pen.box(Rect2(90.0, 9.0, 10.0, 52.0), 1.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
	if pen.detail:
		pen.rows(Rect2(94.0, 12.0, 5.0, 14.0), 2.2, Palette.GOLD)
		pen.rows(Rect2(94.0, 30.0, 5.0, 28.0), 2.2, Palette.GOLD)
	pen.box(body, 3.0, Palette.STEEL_EDGE, Palette.STEEL_HIGH)
	pen.box(body.grow(-4.0), 2.0, Palette.STEEL_HIGH, Palette.STEEL)
	pen.frame(body, 3.0, Palette.STEEL_EDGE)
	for corner: Vector2 in [
			Vector2(6.0, 6.0), Vector2(87.0, 6.0), Vector2(87.0, 64.0), Vector2(6.0, 64.0)]:
		pen.screw(corner, 1.9)
	# The label shows the size.
	var label: Rect2 = Rect2(12.0, 13.0, 62.0, 36.0)
	pen.box(label, 2.0, Palette.PAPER, Palette.PAPER_LOW)
	pen.box(Rect2(12.0, 13.0, 7.0, 36.0), 1.5, trim)
	pen.text(Vector2(47.0, 26.0), _size_text(part.num("size_gb")), 7.0, Palette.INK)
	if pen.detail:
		for index: int in 3:
			var y: float = 36.0 + float(index) * 4.0
			pen.line(
					Vector2(24.0, y), Vector2(68.0 - float(index) * 9.0, y),
					Palette.fade(Palette.INK, 0.45), 0.8)


func _live_storage(pen: PartPen) -> void:
	# The light is steady with no work. It goes on and off faster with more work.
	var level: float = 0.45
	if load > 0.0:
		level = 1.0 if sin(_time * (10.0 + 30.0 * load)) > -0.2 else 0.2
	pen.lamp(Vector2(81.0, 57.0), 1.5, Palette.load_color(load), level * _lit)


## The size of a drive: `500 GB`, or `2 TB` from 1,000 GB.
static func _size_text(gb: float) -> String:
	if gb >= 1000.0:
		return ("%.1f TB" % (gb / 1000.0)).replace(".0", "")
	return "%d GB" % int(gb)


# ---------------------------------------------------------------- power supply

## A supply with more capacity is longer.
static func _supply_depth(of: Part) -> float:
	var capacity: float = of.num("capacity_w")
	return 140.0 if capacity <= 550.0 else (160.0 if capacity <= 850.0 else 180.0)


## One small light for each 150 W of capacity.
static func _supply_pips(of: Part) -> int:
	return clampi(roundi(of.num("capacity_w") / 150.0), 1, 12)


func _draw_psu(pen: PartPen) -> void:
	var depth: float = _supply_depth(part)
	var trim: Color = Palette.trim(part.id)
	# The cables, with a band around them.
	for index: int in 5:
		var y: float = 19.0 + float(index) * 12.0
		var end: float = depth + 25.0 - absf(float(index) - 2.0) * 2.5
		pen.line(Vector2(depth - 2.0, y), Vector2(end, y), Palette.STEEL_DARK, 9.4)
		pen.line(Vector2(depth - 2.0, y), Vector2(end, y), Palette.STEEL_HIGH, 7.6)
		pen.line(Vector2(depth, y - 2.0), Vector2(end - 1.0, y - 2.0), Palette.STEEL_EDGE, 1.2)
		pen.box(Rect2(end - 3.0, y - 3.6, 3.6, 7.2), 0.6, Palette.GOLD, Palette.GOLD_LOW)
	pen.box(Rect2(depth + 7.0, 11.0, 5.0, 64.0), 1.5, trim)
	var body: Rect2 = Rect2(0.0, 0.0, depth, 86.0)
	pen.box(body, 2.5, Palette.STEEL_HIGH, Palette.STEEL_DARK)
	# The holes that let the air out.
	var vent: Rect2 = Rect2(6.0, 9.0, 32.0, 68.0)
	pen.box(vent, 2.0, Palette.STEEL_DARK)
	pen.dots(vent.grow(-1.5), 5.4, 1.9, Palette.PLASTIC)
	# The label shows the capacity.
	var label: Rect2 = Rect2(46.0, 10.0, depth - 56.0, 48.0)
	pen.box(label, 2.0, Palette.PAPER, Palette.PAPER_LOW)
	pen.box(Rect2(46.0, 10.0, 7.0, 48.0), 1.5, trim)
	pen.text(
			Vector2(label.get_center().x + 3.5, 26.0), "%d W" % int(part.num("capacity_w")), 10.5,
			Palette.INK)
	if pen.detail:
		for index: int in 3:
			var y: float = 41.0 + float(index) * 5.0
			pen.line(
					Vector2(58.0, y), Vector2(label.end.x - 6.0, y),
					Palette.fade(Palette.INK, 0.4), 0.8)
	for index: int in _supply_pips(part):
		pen.box(_supply_pip(index), 0.8, Palette.PLASTIC)
	pen.frame(body, 2.5, Palette.STEEL_EDGE)
	for corner: Vector2 in [
			Vector2(3.5, 3.5), Vector2(depth - 3.5, 3.5), Vector2(depth - 3.5, 82.5),
			Vector2(3.5, 82.5)]:
		pen.screw(corner, 1.7)


func _supply_pip(index: int) -> Rect2:
	return Rect2(47.0 + float(index) * 8.5, 66.0, 6.0, 9.0)


func _live_psu(pen: PartPen) -> void:
	var color: Color = Palette.load_color(load)
	var pips: int = _supply_pips(part)
	var busy: int = ceili(load * float(pips))
	for index: int in pips:
		var level: float = _lit if index < busy else 0.22 * _lit
		pen.box(
				_supply_pip(index), 0.8,
				Palette.fade(color if index < busy else Palette.CYAN_LOW, level))
	pen.glow(Vector2(22.0, 43.0), 36.0, Palette.AMBER, 0.45 * _level())
	pen.glow(
			_supply_pip(0).get_center() + Vector2(float(busy) * 4.0, 0.0), 22.0, color,
			0.3 * _level())


# ---------------------------------------------------------------- case

## The largest board that the case holds.
static func _case_board(of: Part) -> Vector2:
	var best: Vector2 = Vector2.ZERO
	var forms: Variant = of.specs.get("forms")
	if forms is Array:
		for form: Variant in forms:
			var board: Vector2 = BOARD_SIZES.get(form, Vector2.ZERO)
			if board.x * board.y > best.x * best.y:
				best = board
	return BOARD_SIZES["ATX"] if best == Vector2.ZERO else best


## The front fans of a case, seen from the side.
static func _case_fans(of: Part) -> Array[Rect2]:
	var real: Vector2 = size_mm(of)
	var fans: Array[Rect2] = []
	var y: float = 26.0
	while y + 120.0 < real.y - 122.0:
		fans.append(Rect2(real.x - 54.0, y, 25.0, 120.0))
		y += 126.0
	return fans


func _draw_case(pen: PartPen) -> void:
	var real: Vector2 = size_mm(part)
	var trim: Color = Palette.trim(part.id)
	var board: Vector2 = _case_board(part)
	var floor_y: float = real.y - 116.0
	for x: float in [26.0, real.x - 70.0]:
		pen.box(Rect2(x, real.y - 12.0, 44.0, 12.0), 2.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
	var shell: Rect2 = Rect2(0.0, 0.0, real.x, real.y - 8.0)
	pen.box(shell, 7.0, Palette.STEEL_HIGH, Palette.STEEL_DARK)
	# The inner space, seen through the open side.
	var room: Rect2 = Rect2(10.0, 12.0, real.x - 36.0, real.y - 30.0)
	pen.box(room, 3.0, Palette.PLASTIC, Palette.STEEL_DARK)
	# The plate that holds the board, with a hole behind the processor and holes for cables.
	var tray: Rect2 = Rect2(Vector2(20.0, 18.0), board + Vector2(12.0, 8.0))
	pen.box(tray, 2.0, Palette.STEEL_DARK, Palette.STEEL)
	pen.frame(
			Rect2(tray.position + Vector2(48.0, 28.0), Vector2(104.0, 96.0)), 6.0,
			Palette.STEEL_HIGH)
	for hole: Vector2 in _board_holes(board):
		pen.disc(Vector2(26.0, 22.0) + hole, 2.6, Palette.GOLD_LOW)
		pen.disc(Vector2(26.0, 22.0) + hole, 1.2, Palette.PLASTIC)
	var y: float = 40.0
	while y + 56.0 < floor_y:
		pen.box(Rect2(tray.end.x + 7.0, y, 11.0, 56.0), 5.0, Palette.PLASTIC)
		pen.frame(Rect2(tray.end.x + 7.0, y, 11.0, 56.0), 5.0, Palette.STEEL_HIGH)
		y += 76.0
	# The cover of the power supply and of the drives.
	var cover: Rect2 = Rect2(10.0, floor_y, real.x - 36.0, 98.0)
	pen.box(cover, 3.0, Palette.STEEL, Palette.STEEL_DARK)
	pen.line(cover.position, Vector2(cover.end.x, floor_y), Palette.STEEL_EDGE, 1.2)
	var bay: Rect2 = Rect2(14.0, floor_y + 8.0, 206.0, 86.0)
	pen.box(bay, 2.0, Palette.PLASTIC)
	pen.frame(bay, 2.0, Palette.STEEL_HIGH)
	var cage: Rect2 = Rect2(real.x - 136.0, floor_y + 12.0, 108.0, 78.0)
	pen.box(cage, 2.0, Palette.PLASTIC)
	pen.rows(cage.grow(-3.0), 19.0, Palette.STEEL_HIGH, 1.0)
	pen.frame(cage, 2.0, Palette.STEEL_HIGH)
	# The back: the hole for the sockets of the board, and the covers of the card slots.
	pen.box(Rect2(2.5, 32.0, 6.0, minf(128.0, board.y - 30.0)), 1.0, Palette.PLASTIC)
	for index: int in 7:
		var at: float = 22.0 + 160.0 + float(index) * 20.32
		if at + 16.0 < floor_y:
			pen.box(Rect2(2.5, at, 6.0, 16.0), 1.0, Palette.ALU, Palette.ALU_LOW)
	# The front: a mesh that lets the air in.
	var front: Rect2 = Rect2(real.x - 22.0, 12.0, 18.0, real.y - 34.0)
	pen.box(front, 3.0, Palette.STEEL_DARK, Palette.PLASTIC)
	pen.dots(front.grow(-2.0), 4.6, 1.3, Palette.STEEL_HIGH)
	pen.line(
			Vector2(real.x - 25.0, 14.0), Vector2(real.x - 25.0, real.y - 24.0),
			Palette.fade(trim, 0.9), 1.4)
	pen.columns(Rect2(40.0, 4.5, real.x - 110.0, 4.0), 7.0, Palette.PLASTIC, 2.4)
	for fan: Rect2 in _case_fans(part):
		pen.box(fan, 2.0, Palette.PLASTIC_HIGH, Palette.PLASTIC)
	pen.frame(room, 3.0, Palette.STEEL_EDGE)
	pen.frame(shell, 7.0, Palette.STEEL_EDGE)


func _live_case(pen: PartPen) -> void:
	var real: Vector2 = size_mm(part)
	var color: Color = Palette.load_color(load)
	pen.glow(Vector2(real.x * 0.45, real.y * 0.4), real.x * 0.62, color, 0.5 * _level())
	for fan: Rect2 in _case_fans(part):
		pen.glow(fan.get_center(), 70.0, color, 0.35 * _level())
		# The hub of the fan. The blades move behind it.
		var hub: Rect2 = Rect2(
				fan.position.x + 2.0, fan.get_center().y - 17.0, fan.size.x - 4.0, 34.0)
		pen.box(hub, 2.0, Palette.STEEL_HIGH, Palette.STEEL_DARK)
		pen.box(
				Rect2(hub.position.x, hub.get_center().y - 2.0, hub.size.x, 4.0), 1.0,
				Palette.mix(Palette.trim(part.id), color, _lit))
		pen.frame(fan, 2.0, Palette.STEEL_EDGE)
	pen.lamp(Vector2(real.x - 13.0, 8.0), 1.8, Palette.GOOD, _lit)
