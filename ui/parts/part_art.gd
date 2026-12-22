class_name PartArt
extends Control
## The picture of one part in the flat style of version 0.2. The specifications of the
## part make the picture: the length, the fans, the slots, the sticks, the watts, the cores.
##
## Each shape has one flat color. A raised shape puts one hard shadow on the shape below it.
## The outline of the part is thick, and a detail is thin. A small picture has no details.
##
## The body draws only after a change. The fans are nodes that turn, and the lights are on
## a layer of their own. So a machine at work draws no body again.

## FREE is a part on the table, in the shop, or in the hand. INSTALLED is a part in a case.
## Memory, graphics cards, and drives show their thin edge there. Other parts have one view.
enum View { FREE, INSTALLED }

## The space around the picture for the marks of a state, in pixels.
const PAD: float = 10.0
## The dark ring around a fan, in millimeters.
const FAN_RIM: float = 5.0
## The smallest radius of a fan of a card, in millimeters.
const FAN_SMALLEST: float = 8.0
## The seconds that a fan needs to reach its speed.
const START_SECONDS: float = 1.5
## The distance of the shadow of a lifted part, in millimeters.
const SHADOW_MM: float = 3.0
## The seconds that a refused part shakes.
const SHAKE_SECONDS: float = 0.3

var part: Part:
	set(value):
		part = value
		_rebuild()
var view: View = View.FREE:
	set(value):
		if view != value:
			view = value
			_rebuild()
## Pixels for each millimeter. With 0, the picture fills the control.
var px_per_mm: float = 0.0:
	set(value):
		if px_per_mm != value:
			px_per_mm = value
			_rebuild()
## For installed memory: the slots of the board that the sticks of the kit use.
var places: PackedInt32Array = PackedInt32Array():
	set(value):
		if places != value:
			places = value
			_rebuild()
var hovered: bool = false:
	set(value):
		if hovered != value:
			hovered = value
			_mark()
var selected: bool = false:
	set(value):
		if selected != value:
			selected = value
			_mark()
## The part does not fit at this place. It shakes for a moment.
var refused: bool = false:
	set(value):
		if refused != value:
			refused = value
			_shake = SHAKE_SECONDS if value else 0.0
			_mark()
var powered: bool = false:
	set(value):
		if powered != value:
			powered = value
			_mark()
## The part is too hot. Red lines of hot air move above it.
var hot: bool = false:
	set(value):
		if hot != value:
			hot = value
			_mark()
## The part is as dark as a room with no light. Only its outline shows.
var dark: bool = false:
	set(value):
		if dark != value:
			dark = value
			_rebuild()
## The part is in the hand of the player. It has one hard shadow, close below it.
var lifted: bool = false:
	set(value):
		if lifted != value:
			lifted = value
			_rebuild()
## The work of the part, from 0 to 1. At 1 the last light is red.
var load: float = 0.0:
	set(value):
		load = clampf(value, 0.0, 1.0)
		_wake()
## The turns of a fan in one second, when the part has power.
var fan_speed: float = 0.0:
	set(value):
		fan_speed = maxf(value, 0.0)
		_wake()
## False while a machine starts and the lights of this part did not come on yet.
var lit: bool = true:
	set(value):
		if lit != value:
			lit = value
			_mark()
## The seconds in which the fan stops after the power goes.
var spin_seconds: float = 1.6

## The number of times that a change asked for a new picture. A test reads it.
var redraws: int = 0

var _ink: Ink
var _s: float = 1.0
var _detail: bool = true
var _thick: float = 2.5
var _thin: float = 1.0
var _fans: Array[Fan] = []
var _lamps: Array[Lamp] = []
var _live: Live
## The turns of the fan in one second now.
var _turns: float = 0.0
## The load that the lights show now. It follows `load`.
var _level: float = 0.0
var _clock: float = 0.0
var _shake: float = 0.0
## The lights and the lines that the live layer showed last.
var _shown: int = -1


## One light of a part.
class Lamp:
	var rect: Rect2
	var color: Color = Tone.SPOT
	## The load from which the light is on. 0 is on with the power.
	var need: float = 0.0
	## The light is red at full load.
	var is_last: bool = false
	## The light goes on and off while the part works.
	var blinks: bool = false


## The blades and the hub of one fan. The node turns, so it draws one time only.
class Fan:
	extends Node2D
	var radius: float = 20.0
	var blades: int = 7
	var hub: Color = Tone.SPOT
	var width: float = 1.0
	var is_fine: bool = true

	func _draw() -> void:
		paint(Ink.new(self))

	func paint(ink: Ink) -> void:
		var turn: float = TAU / float(blades)
		for index: int in blades:
			var a: float = turn * float(index)
			var shape: PackedVector2Array = PackedVector2Array([
				Vector2.from_angle(a) * radius * 0.3, Vector2.from_angle(a + turn * 0.12) * radius * 0.93,
				Vector2.from_angle(a + turn * 0.72) * radius * 0.93, Vector2.from_angle(a + turn * 0.55) * radius * 0.3,
			])
			ink.fill(shape, Tone.BLADE)
			if is_fine:
				ink.line(shape[0], shape[1], Tone.NIGHT_0, width)
		ink.disc(Vector2.ZERO, radius * 0.32, Tone.NIGHT_0)
		ink.disc(Vector2.ZERO, radius * 0.24, hub)


## The lights, the hot air, and the marks of a state. It lies above the fans.
class Live:
	extends Control
	var art: PartArt

	func _draw() -> void:
		art.paint_live(Ink.new(self))


# ------------------------------------------------------------------- the shapes of a part

## The center and the radius of each fan of a part, in millimeters.
static func fans_of(of: Part, how: View) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if of == null:
		return out
	var size: Vector2 = PartSizes.size_mm(of, how)
	if of.type == "gpu" and how == View.FREE:
		# The fans keep the right end of the card free for the stripe and the label.
		var count: int = clampi(int(of.num("fans")), 0, 4)
		var from: float = 12.0
		var to: float = size.x - 48.0
		# A short card shows fewer fans, so that each fan is large enough to see.
		while count > 1 and (to - from) / float(count) / 2.0 - FAN_RIM - 1.0 < FAN_SMALLEST:
			count -= 1
		if count > 0:
			var room: float = (to - from) / float(count)
			var radius: float = minf(38.0, room / 2.0 - FAN_RIM - 1.0)
			for index: int in count:
				out.append(Vector3(from + room * (float(index) + 0.5), 50.0, radius))
	elif of.type == "cooler":
		out.append(Vector3(size.x / 2.0, size.y * 0.44, minf(size.x - 22.0, 116.0) / 2.0 - 2.0))
	return out


## The place of the memory label of a free card.
static func card_label(card: Part) -> Rect2:
	var length: float = PartSizes.size_mm(card, View.FREE).x
	return Rect2(length - 42.0, 86.0, 38.0, 13.0)


## The stripe of a free card, in the color of the card. It cuts the top right corner.
static func card_band(card: Part) -> PackedVector2Array:
	var length: float = PartSizes.size_mm(card, View.FREE).x
	return PackedVector2Array([
		Vector2(length - 40.0, 4.0), Vector2(length - 28.0, 4.0), Vector2(length - 2.0, 30.0),
		Vector2(length - 2.0, 42.0),
	])


## The place of the battery of a board: at the right of the card slots, below the memory.
static func board_battery(board: Part) -> Rect2:
	var size: Vector2 = PartSizes.size_mm(board, View.FREE)
	var top: float = minf(PartSizes.first_card_y(board) + 8.0, size.y - 26.0)
	return Rect2(size.x - 34.0, top, 20.0, 20.0)


## The move of the shadow of a lifted part, in pixels. It is small, so the shadow
## always touches the part.
static func shadow_offset(scale: float) -> Vector2:
	var move: float = clampf(SHADOW_MM * scale, 1.5, PAD - 2.0)
	return Vector2(move, move)


# ------------------------------------------------------------------- the control

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_live = Live.new()
	_live.art = self
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_live)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_live.size = size
		if px_per_mm <= 0.0:
			_rebuild()


func _get_minimum_size() -> Vector2:
	if px_per_mm <= 0.0 or part == null:
		return Vector2.ZERO
	return _size_mm() * px_per_mm + Vector2(PAD, PAD) * 2.0


func _process(delta: float) -> void:
	advance(delta)


func _draw() -> void:
	paint(Ink.new(self))


## The pixels for each millimeter that the picture uses now.
func scale_now() -> float:
	if px_per_mm > 0.0 or part == null:
		return maxf(px_per_mm, 0.01)
	var real: Vector2 = _size_mm()
	var room: Vector2 = (size - Vector2(PAD, PAD) * 2.0).max(Vector2(1.0, 1.0))
	return maxf(minf(room.x / real.x, room.y / real.y), 0.01)


## The place of the body of the part in the control, in pixels.
func body_rect() -> Rect2:
	if part == null:
		return Rect2(_origin(), Vector2.ZERO)
	return Rect2(_origin(), _size_mm() * scale_now())


func fans() -> Array[Fan]:
	return _fans


## The turns of the fan in one second now.
func fan_turns() -> float:
	return _turns


## True while a fan turns, a light changes, or a mark moves.
func is_moving() -> bool:
	var goal: float = fan_speed if powered and not _fans.is_empty() else 0.0
	var level_goal: float = load if powered and lit else 0.0
	return _turns != goal or _turns > 0.0 or _level != level_goal or _shake > 0.0 \
			or (hot and not dark) or _blinks()


## The colors of the lights that are on now.
func lamp_colors() -> Array[Color]:
	var out: Array[Color] = []
	for lamp: Lamp in _lamps:
		if _is_on(lamp):
			out.append(_lamp_color(lamp))
	return out


## The edge of each stick of installed memory, in millimeters from the first slot.
func edges() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if part == null or part.type != "memory":
		return out
	var used: PackedInt32Array = places
	if used.is_empty():
		for index: int in PartSizes.stick_count(part):
			used.append(index)
	for place: int in used:
		out.append(Rect2(
				Vector2(float(place) * PartSizes.STICK_PITCH + (PartSizes.STICK_PITCH - PartSizes.STICK_EDGE.x) / 2.0, 0.0),
				PartSizes.STICK_EDGE))
	return out


## Moves the fans, the lights, and the marks by some seconds.
func advance(delta: float) -> void:
	_clock += delta
	var goal: float = fan_speed if powered and not _fans.is_empty() else 0.0
	var pace: float = 1.0 / maxf(START_SECONDS if goal > _turns else spin_seconds, 0.01)
	_turns = move_toward(_turns, goal, delta * pace * maxf(maxf(fan_speed, _turns), 0.2))
	for fan: Fan in _fans:
		fan.rotation = fposmod(fan.rotation + _turns * TAU * delta, TAU)
	_level = move_toward(_level, load if powered and lit else 0.0, delta * 2.0)
	_shake = maxf(_shake - delta, 0.0)
	_show_live()
	set_process(is_moving())


## Ends each move at once: the fans have their speed, and the lights show the load.
func settle() -> void:
	_turns = fan_speed if powered and not _fans.is_empty() else 0.0
	_level = load if powered and lit else 0.0
	_shake = 0.0
	_show_live()
	set_process(is_moving())


# ------------------------------------------------------------------- after a change

## The part, the view, or the scale changed: the body, the fans, and the lights are new.
func _rebuild() -> void:
	redraws += 1
	for fan: Fan in _fans:
		remove_child(fan)
		fan.free()
	_fans.clear()
	_lamps.clear()
	if part != null:
		_s = scale_now()
		if not dark:
			for place: Vector3 in fans_of(part, view):
				var fan: Fan = Fan.new()
				fan.position = _origin() + Vector2(place.x, place.y) * _s
				fan.radius = place.z * _s
				fan.blades = 9 if part.type == "gpu" else 7
				fan.hub = Palette.trim(part.id)
				fan.width = clampf(_s * 1.6, 0.8, 1.2)
				fan.is_fine = _s >= 0.42
				fan.rotation = float(_fans.size()) * 0.7
				add_child(fan)
				_fans.append(fan)
		# The body tells where the lights are, so one pass with no canvas finds them.
		paint(Ink.new(null))
	move_child(_live, -1)
	update_minimum_size()
	queue_redraw()
	_shown = -1
	_wake()


## A state changed: the live layer draws again.
func _mark() -> void:
	redraws += 1
	_shown = -1
	_wake()


func _wake() -> void:
	_show_live()
	set_process(is_moving())


## Draws the live layer again only if a light or a line changed.
func _show_live() -> void:
	var now: int = 0
	for index: int in _lamps.size():
		if _is_on(_lamps[index]):
			now |= 1 << index
			if _lamp_color(_lamps[index]) == Tone.RED:
				now |= 1 << 30
	if hot and not dark:
		now |= (int(_clock * 8.0) % 4) << 26
	if _shake > 0.0:
		now |= (int(_clock * 40.0) % 2 + 1) << 28
	if now != _shown:
		if _shown != -1:
			redraws += 1
		_shown = now
		_live.queue_redraw()


func _blinks() -> bool:
	if not powered or not lit or dark or load <= 0.0:
		return false
	for lamp: Lamp in _lamps:
		if lamp.blinks:
			return true
	return false


func _is_on(lamp: Lamp) -> bool:
	if dark or not powered or not lit:
		return false
	if lamp.blinks:
		return load > 0.0 and fposmod(_clock * (2.0 + load * 6.0), 1.0) < 0.5
	return lamp.need <= 0.0 or _level >= lamp.need - 0.001


func _lamp_color(lamp: Lamp) -> Color:
	return Tone.RED if lamp.is_last and _level >= 0.98 else lamp.color


## The top left of the body. A picture that fills its control has its center in the control.
func _origin() -> Vector2:
	if px_per_mm > 0.0 or part == null:
		return Vector2(PAD, PAD)
	return ((size - _size_mm() * scale_now()) / 2.0).max(Vector2(PAD, PAD))


func _size_mm() -> Vector2:
	var real: Vector2 = PartSizes.size_mm(part, view)
	if part.type == "memory" and view == View.INSTALLED and not places.is_empty():
		var last: int = 0
		for place: int in places:
			last = maxi(last, place)
		real.x = float(last + 1) * PartSizes.STICK_PITCH
	return real


# ------------------------------------------------------------------- the drawing

## Draws the body of the part. With no canvas, it only finds the places of the lights.
func paint(ink: Ink) -> void:
	if part == null:
		return
	_ink = ink
	_s = scale_now()
	_detail = _s >= 0.42 and not dark
	_thick = clampf(2.5 * _s / 0.8, 1.2, 2.5)
	_thin = clampf(_s * 1.6, 0.8, 1.2)
	_lamps.clear()
	if lifted and not dark:
		_ink.box(Rect2(_origin() + shadow_offset(_s), _size_mm() * _s), Tone.NIGHT_0)
	match part.type:
		"gpu":
			if view == View.INSTALLED:
				_card_edge()
			else:
				_card()
		"cpu":
			_chip()
		"motherboard":
			_board()
		"cooler":
			_cooler()
		"memory":
			if view == View.INSTALLED:
				_sticks_edge()
			else:
				_sticks()
		"storage":
			if view == View.INSTALLED:
				_drive_edge()
			else:
				_drive()
		"psu":
			_supply()
		"case":
			_case()


## Draws the lights, the hot air, and the marks of the states.
func paint_live(ink: Ink) -> void:
	if part == null:
		return
	var box: Rect2 = body_rect()
	if not dark:
		for lamp: Lamp in _lamps:
			ink.box(lamp.rect, _lamp_color(lamp) if _is_on(lamp) else Tone.UNLIT)
			if _detail:
				ink.frame(lamp.rect, Tone.NIGHT_0, _thin)
	if refused:
		# Red is a warning: the part does not fit here.
		var move: Vector2 = Vector2((float(int(_clock * 40.0) % 2) * 2.0 - 1.0) * 2.0, 0.0) if _shake > 0.0 else Vector2.ZERO
		var shaken: Rect2 = Rect2(box.position + move, box.size)
		ink.hatch_box(shaken, 9.0, 45.0, Tone.RED, 2.0)
		ink.frame(shaken.grow(2.0), Tone.RED, 3.0)
	if hot and not dark:
		ink.frame(box.grow(2.0), Tone.RED, 3.0)
		# The lines of hot air stay in the picture, and a very small part has none.
		var low: float = box.position.y + minf(26.0, box.size.y * 0.5)
		var high: float = box.position.y - PAD + 4.0
		var rise: float = float(int(_clock * 8.0) % 4) * 0.8
		var swing: float = minf(4.0, box.size.x * 0.08)
		for line: int in (3 if box.size.x >= 40.0 else 0):
			var x: float = box.position.x + box.size.x * (0.3 + 0.2 * float(line))
			var points: PackedVector2Array = PackedVector2Array()
			for step: int in 5:
				points.append(Vector2(x + (swing if step % 2 == 0 else -swing), lerpf(low, high, float(step) / 4.0) - rise))
			ink.edge(points, Tone.RED, 2.2, false)
	if hovered:
		ink.frame(box.grow(2.0), Tone.BONE, 2.5)
	if selected:
		var arm: float = 12.0
		var room: Rect2 = box.grow(5.0)
		for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0)]:
			var at: Vector2 = room.position + room.size * corner
			var way: Vector2 = Vector2(1.0, 1.0) - corner * 2.0
			ink.box(Rect2(minf(at.x, at.x + way.x * arm), at.y - 1.5, arm, 3.0), Tone.SPOT)
			ink.box(Rect2(at.x - 1.5, minf(at.y, at.y + way.y * arm), 3.0, arm), Tone.SPOT)


func _r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_origin() + Vector2(x, y) * _s, Vector2(w, h) * _s)


func _p(x: float, y: float) -> Vector2:
	return _origin() + Vector2(x, y) * _s


func _points(mm: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in mm:
		out.append(_p(point.x, point.y))
	return out


## The main shape of a part: a flat box with the thick outline. In the dark it is the
## only thing that shows, as a thin line.
func _solid(x: float, y: float, w: float, h: float, color: Color) -> void:
	var rect: Rect2 = _r(x, y, w, h)
	if dark:
		_ink.box(rect, Tone.NIGHT_0)
		_ink.frame(rect, Tone.NIGHT_2, 1.0)
		return
	_ink.box(rect, color)
	_ink.frame(rect, Tone.NIGHT_0, _thick)


## A shape on the part: a flat box with a thin outline, and its hard shadow.
func _raised(x: float, y: float, w: float, h: float, color: Color, shadow: float = 2.0) -> void:
	if dark:
		return
	if shadow > 0.0:
		_ink.box(_r(x + shadow, y + shadow, w, h), Tone.SHADE)
	_ink.box(_r(x, y, w, h), color)
	_ink.frame(_r(x, y, w, h), Tone.NIGHT_0, _thin)


## A flat box with no outline.
func _flat(x: float, y: float, w: float, h: float, color: Color) -> void:
	if not dark:
		_ink.box(_r(x, y, w, h), color)


## A thin line. A small picture does not have it.
func _line(x0: float, y0: float, x1: float, y1: float, color: Color = Tone.NIGHT_0) -> void:
	if _detail:
		_ink.line(_p(x0, y0), _p(x1, y1), color, _thin)


## Lines across a box, as the fins of a heat sink.
func _fins(x: float, y: float, w: float, h: float, pitch: float, upright: bool,
		color: Color = Tone.NIGHT_0) -> void:
	if not _detail:
		return
	var step: float = pitch
	while step * _s < 2.6:
		step *= 2.0
	var at: float = step / 2.0
	while at < (w if upright else h):
		if upright:
			_ink.line(_p(x + at, y), _p(x + at, y + h), color, _thin)
		else:
			_ink.line(_p(x, y + at), _p(x + w, y + at), color, _thin)
		at += step


## Tells the live layer about one light.
func _lamp(x: float, y: float, w: float, h: float, need: float = 0.0, is_last: bool = false,
		blinks: bool = false) -> void:
	var lamp: Lamp = Lamp.new()
	lamp.rect = _r(x, y, w, h)
	lamp.need = need
	lamp.is_last = is_last
	lamp.blinks = blinks
	_lamps.append(lamp)


## A row of lights that shows the load. At full load the last light is red.
func _load_bar(x: float, y: float, w: float, h: float, count: int) -> void:
	var one: float = w / float(count)
	for index: int in count:
		_lamp(x + float(index) * one, y, one - 1.2, h, float(index + 1) / float(count) - 0.999 / float(count),
				index == count - 1)


func _text(x: float, y: float, value: String, high_mm: float, color: Color = Tone.NIGHT_0) -> void:
	var points: int = roundi(high_mm * _s)
	if dark or points < 8:
		return
	_ink.text_center(ArtFonts.typed_bold(), _p(x, y), value, points, color)


## The hole of a fan: a dark disc. The blades are a node of their own.
func _fan_well(place: Vector3) -> void:
	if dark:
		_ink.ring(_p(place.x, place.y), place.z * _s, Tone.NIGHT_2, 1.0)
		return
	_ink.disc(_p(place.x, place.y), (place.z + FAN_RIM) * _s, Tone.GRAPHITE)
	_ink.disc(_p(place.x, place.y), (place.z + 2.0) * _s, Tone.NIGHT_0)
	_ink.disc(_p(place.x, place.y), place.z * _s, Tone.SLOT)


## The power plugs of a card: one for each 150 W above the 75 W of the slot.
func _plugs() -> int:
	return clampi(ceili((part.watts - 75.0) / 150.0), 0, 3)


# ------------------------------------------------------------------- the parts

## A graphics card, from the side of its fans.
func _card() -> void:
	var length: float = _size_mm().x
	# The bracket and the board.
	_flat(0.0, 2.0, 3.0, 116.0, Tone.STEEL)
	_flat(0.0, 2.0, 12.0, 3.0, Tone.STEEL)
	_solid(4.0, 10.0, length - 6.0, 96.0, Tone.BOARD_GREEN)
	# The contacts, in two groups.
	_raised(44.0, 106.0, 11.0, 9.0, Tone.GOLD, 0.0)
	_raised(58.0, 106.0, 71.0, 9.0, Tone.GOLD, 0.0)
	_fins(58.0, 106.0, 71.0, 9.0, 3.0, true)
	# The cover. Its right end is cut at an angle.
	var cover: PackedVector2Array = _points(PackedVector2Array([
		Vector2(9.0, 4.0), Vector2(length - 28.0, 4.0), Vector2(length - 2.0, 30.0), Vector2(length - 2.0, 102.0),
		Vector2(9.0, 102.0),
	]))
	if dark:
		_ink.fill(cover, Tone.NIGHT_0)
		_ink.edge(cover, Tone.NIGHT_2, 1.0)
	else:
		_ink.fill(cover, Tone.GRAPHITE)
		# The fins of the heat sink show between the fans.
		_flat(14.0, 16.0, length - 64.0, 68.0, Tone.STEEL_LOW)
		_fins(14.0, 16.0, length - 64.0, 68.0, 3.2, true)
		_flat(9.0, 86.0, length - 11.0, 16.0, Tone.GRAPHITE_HIGH)
		_flat(9.0, 4.0, length - 49.0, 9.0, Tone.GRAPHITE_HIGH)
		# One stripe in the color of the card, at an angle.
		_ink.fill(_points(card_band(part)), Palette.trim(part.id))
		_ink.edge(cover, Tone.NIGHT_0, _thick)
	for place: Vector3 in fans_of(part, view):
		_fan_well(place)
	for index: int in _plugs():
		_raised(length - 78.0 - float(index) * 22.0, 0.0, 18.0, 7.0, Tone.SLOT, 0.0)
	_load_bar(14.0, 91.0, 46.0, 6.0, 6)
	var label: Rect2 = card_label(part)
	_text(label.get_center().x, label.end.y - 2.5, "%d GB" % int(part.num("vram_gb")), 9.0, Tone.BONE)


## A graphics card in its slot. A person sees its top edge: the back plate, the board,
## the cover with its lights, and the power plugs.
func _card_edge() -> void:
	var size: Vector2 = _size_mm()
	var length: float = size.x
	var thick: float = size.y
	_flat(-3.0, -3.0, 5.0, thick + 6.0, Tone.STEEL)
	_solid(2.0, 0.0, length - 2.0, thick, Tone.GRAPHITE)
	_flat(2.0, 0.0, length - 2.0, 4.0, Tone.GRAPHITE_HIGH)
	_flat(2.0, 4.0, length - 2.0, 2.5, Tone.BOARD_GREEN)
	# The fins of the heat sink, between the cover and the board.
	_flat(10.0, 6.5, length - 40.0, thick - 20.0, Tone.STEEL_LOW)
	_fins(10.0, 6.5, length - 40.0, thick - 20.0, 3.2, true)
	_flat(2.0, thick - 13.5, length - 2.0, 13.5, Tone.GRAPHITE)
	_line(2.0, thick - 13.5, length, thick - 13.5)
	_flat(length - 46.0, 6.5, 10.0, thick - 20.0, Palette.trim(part.id))
	_load_bar(12.0, thick - 10.0, minf(90.0, length * 0.36), 6.5, 8)
	for index: int in _plugs():
		_raised(length - 30.0 - float(index) * 22.0, thick - 11.0, 18.0, 8.5, Tone.SLOT, 0.0)
		_fins(length - 30.0 - float(index) * 22.0, thick - 11.0, 18.0, 8.5, 4.5, true, Tone.UNLIT)
	if not dark:
		_ink.frame(_r(2.0, 0.0, length - 2.0, thick), Tone.NIGHT_0, _thick)


## A processor. Each core is one square on its lid.
func _chip() -> void:
	_solid(0.0, 0.0, 40.0, 40.0, Tone.BOARD_GREEN)
	_raised(4.0, 4.0, 32.0, 32.0, Tone.STEEL, 1.2)
	_flat(4.0, 30.0, 32.0, 6.0, Tone.STEEL_LOW)
	var cores: int = clampi(int(part.num("cores")), 1, 64)
	var columns: int = ceili(sqrt(float(cores)))
	var rows: int = ceili(float(cores) / float(columns))
	var cell: float = minf(22.0 / float(columns), 22.0 / float(rows))
	for index: int in cores:
		var at: Vector2 = Vector2(
				20.0 - cell * float(columns) / 2.0 + cell * float(index % columns),
				17.0 - cell * float(rows) / 2.0 + cell * float(index / columns))
		_flat(at.x + cell * 0.14, at.y + cell * 0.14, cell * 0.72, cell * 0.72, Tone.STEEL_LOW)
	if not dark:
		_ink.fill(_points(PackedVector2Array([Vector2(0.0, 40.0), Vector2(7.0, 40.0), Vector2(0.0, 33.0)])), Tone.GOLD)


## A motherboard. Each memory slot and each card slot is a place of its own.
func _board() -> void:
	var box: Vector2 = _size_mm()
	var trim: Color = Palette.trim(part.id)
	var socket: Vector2 = PartSizes.socket(part)
	_solid(0.0, 0.0, box.x, box.y, Tone.BOARD_DARK)
	# A few traces from the processor to the memory, and no more.
	for trace: int in 5:
		var y: float = socket.y - 16.0 + float(trace) * 8.0
		_line(socket.x + 26.0, y, PartSizes.memory_x(part) - 4.0, y + (float(trace) - 2.0) * 3.0, Tone.TRACE)
	# The plugs at the back, and the heat sinks around the socket.
	var back: float = minf(132.0, box.y - 60.0)
	_raised(0.0, 8.0, 30.0, back, Tone.STEEL_LOW)
	_fins(0.0, 8.0, 30.0, back, 22.0, false)
	_raised(socket.x - 58.0, socket.y - 34.0, 20.0, 76.0, Tone.UNLIT)
	_fins(socket.x - 58.0, socket.y - 34.0, 20.0, 76.0, 4.0, false)
	_raised(socket.x - 30.0, 10.0, 66.0, 18.0, Tone.UNLIT)
	_fins(socket.x - 30.0, 10.0, 66.0, 18.0, 4.0, true)
	_flat(socket.x - 58.0, socket.y - 34.0, 20.0, 5.0, trim)
	_raised(socket.x - 26.0, socket.y - 26.0, 52.0, 52.0, Tone.STEEL_LOW, 1.5)
	_flat(socket.x - 20.0, socket.y - 20.0, 40.0, 40.0, Tone.SLOT)
	# The memory slots: one dark slot with two latches for each.
	for index: int in PartSizes.memory_count(part):
		var slot: Rect2 = PartSizes.memory_slot(part, index)
		_flat(slot.position.x, slot.position.y - 4.0, slot.size.x, slot.size.y + 8.0, Tone.SLOT)
		_flat(slot.position.x - 0.6, slot.position.y - 6.0, slot.size.x + 1.2, 5.0, Tone.BONE)
		_flat(slot.position.x - 0.6, slot.end.y + 1.0, slot.size.x + 1.2, 5.0, Tone.BONE)
	_raised(box.x - 11.0, 52.0, 8.0, 54.0, Tone.SLOT, 0.0)
	# The card slots, each with its lock.
	for index: int in PartSizes.card_count(part):
		var bar: Rect2 = PartSizes.card_slot_bar(part, index)
		_raised(bar.position.x, bar.position.y, bar.size.x, bar.size.y, Tone.SLOT, 1.0)
		_flat(bar.end.x, bar.position.y - 1.0, 6.0, bar.size.y + 2.0, trim if index == 0 else Tone.BONE)
	# The chip set, on a board that has the room, and the battery.
	if box.y >= 240.0:
		_raised(box.x - 96.0, box.y - 82.0, 52.0, 52.0, Tone.UNLIT)
		if not dark:
			_ink.fill(_points(PackedVector2Array([
				Vector2(box.x - 96.0, box.y - 44.0), Vector2(box.x - 58.0, box.y - 82.0),
				Vector2(box.x - 44.0, box.y - 82.0), Vector2(box.x - 96.0, box.y - 30.0),
			])), trim)
	if not dark:
		var battery: Rect2 = board_battery(part)
		_ink.disc(_p(battery.get_center().x, battery.get_center().y), battery.size.x / 2.0 * _s, Tone.NIGHT_0)
		_ink.disc(_p(battery.get_center().x, battery.get_center().y), (battery.size.x / 2.0 - 1.4) * _s, Tone.STEEL)
	_lamp(box.x - 20.0, box.y - 14.0, 12.0, 5.0)
	_lamp(box.x - 36.0, box.y - 14.0, 12.0, 5.0, 0.3)


## A tower cooler: the fan in front of a stack of fins, and the ends of the heat pipes.
func _cooler() -> void:
	var box: Vector2 = _size_mm()
	_solid(7.0, 0.0, box.x - 14.0, box.y - 14.0, Tone.STEEL)
	_fins(7.0, 0.0, box.x - 14.0, box.y - 14.0, 4.2, false, Tone.STEEL_LOW)
	_flat(box.x - 21.0, 0.0, 14.0, box.y - 14.0, Tone.STEEL_LOW)
	for pipe: int in 4:
		_raised(box.x / 2.0 - 33.5 + float(pipe) * 20.0, box.y - 16.0, 7.0, 12.0, Tone.COPPER, 0.0)
	_raised(box.x / 2.0 - 24.0, box.y - 6.0, 48.0, 6.0, Tone.STEEL_LOW, 0.0)
	var place: Vector3 = fans_of(part, view)[0]
	var frame: float = place.z + FAN_RIM + 2.0
	_raised(place.x - frame, place.y - frame, frame * 2.0, frame * 2.0, Tone.GRAPHITE)
	_fan_well(place)
	_lamp(place.x - frame + 3.0, place.y + frame - 7.0, 9.0, 4.0)


## A memory kit on the table: each stick lies flat, with its heat spreader up.
func _sticks() -> void:
	var count: int = PartSizes.stick_count(part)
	var trim: Color = Palette.trim(part.id)
	var long: float = PartSizes.STICK_FLAT.x
	for index: int in count:
		var y: float = float(index) * (PartSizes.STICK_FLAT.y + PartSizes.STICK_GAP)
		_solid(0.0, y + 4.0, long, 27.0, Tone.BOARD_GREEN)
		_flat(3.0, y + 25.5, long - 6.0, 5.0, Tone.GOLD)
		_fins(3.0, y + 25.5, long - 6.0, 5.0, 2.6, true)
		_flat(69.0, y + 26.0, 3.0, 5.5, Tone.NIGHT_0)
		# The heat spreader has the color of the kit. Its top side has teeth.
		_raised(2.0, y, long - 4.0, 23.0, trim, 1.2)
		for tooth: int in 6:
			_flat(12.0 + float(tooth) * 20.0, y - 0.5, 8.0, 4.5, Tone.NIGHT_0)
		_flat(2.0, y + 17.0, long - 4.0, 6.0, Color(Tone.NIGHT_0, 0.28))
		_raised(84.0, y + 7.0, 38.0, 12.0, Tone.BONE, 0.0)
		_text(103.0, y + 16.3, "%d GB" % (int(part.num("size_gb")) / count), 8.5)


## A memory kit in its slots: a person sees the top edge of each stick. The edges have
## the color of the kit, so a person counts the sticks at a small size.
func _sticks_edge() -> void:
	var trim: Color = Palette.trim(part.id)
	for edge: Rect2 in edges():
		var x: float = edge.position.x
		var rect: Rect2 = _r(x, 0.0, edge.size.x, edge.size.y)
		if dark:
			_ink.frame(rect, Tone.NIGHT_2, 1.0)
			continue
		_ink.box(rect, trim)
		_ink.frame(rect, Tone.NIGHT_0, clampf(_s * 1.4, 0.7, 1.2))
		_line(x + edge.size.x / 2.0, 10.0, x + edge.size.x / 2.0, edge.size.y - 6.0)
		_lamp(x + 1.6, 3.0, edge.size.x - 3.2, 5.0, 0.2)
		# The two latches are closed.
		_flat(x - 0.6, -4.0, edge.size.x + 1.2, 4.0, Tone.BONE)
		_flat(x - 0.6, edge.size.y, edge.size.x + 1.2, 4.0, Tone.BONE)


## A drive on the table: the label, and the plug at its end.
func _drive() -> void:
	_solid(0.0, 0.0, 100.0, 70.0, Tone.GRAPHITE)
	_flat(0.0, 62.0, 100.0, 8.0, Tone.GRAPHITE_HIGH)
	_raised(8.0, 9.0, 62.0, 46.0, Tone.BONE, 1.5)
	_flat(8.0, 9.0, 7.0, 46.0, Palette.trim(part.id))
	_text(42.0, 30.0, "%d" % int(part.num("size_gb")), 15.0)
	_text(42.0, 44.0, "GB", 9.0)
	_raised(90.0, 8.0, 10.0, 34.0, Tone.GOLD, 0.0)
	_fins(90.0, 8.0, 10.0, 34.0, 3.0, false)
	_raised(90.0, 46.0, 10.0, 14.0, Tone.GOLD, 0.0)
	_lamp(76.0, 60.0, 8.0, 4.0, 0.0, false, true)


## A drive in its bay: a thin edge on a steel tray.
func _drive_edge() -> void:
	var high: float = PartSizes.DRIVE_EDGE.y - 2.0
	_flat(-3.0, high - 0.5, 106.0, 2.5, Tone.STEEL_LOW)
	_solid(0.0, 0.0, 100.0, high, Tone.GRAPHITE)
	_flat(0.0, 0.0, 22.0, high, Palette.trim(part.id))
	_flat(94.0, 1.0, 6.0, high - 2.0, Tone.GOLD)
	_lamp(28.0, 2.2, 7.0, 2.8, 0.0, false, true)
	if not dark:
		_ink.frame(_r(0.0, 0.0, 100.0, high), Tone.NIGHT_0, clampf(_thick * 0.6, 0.8, 1.5))


## A power supply. The watts are the largest thing on its label.
func _supply() -> void:
	var depth: float = PartSizes.supply_depth(part)
	var trim: Color = Palette.trim(part.id)
	# The cables: one has the color of the supply.
	for cable: int in 5:
		_raised(depth - 2.0, 12.0 + float(cable) * 14.0, PartSizes.SUPPLY_CABLES - 6.0 + float(cable % 2) * 6.0, 7.0,
				trim if cable == 1 else Tone.SLOT, 0.0)
	_solid(0.0, 0.0, depth, 86.0, Tone.GRAPHITE)
	_flat(0.0, 74.0, depth, 12.0, Tone.BAY)
	# The grille of the fan.
	_flat(8.0, 10.0, depth * 0.27, 58.0, Tone.SLOT)
	_fins(8.0, 10.0, depth * 0.27, 58.0, 5.0, false, Tone.UNLIT)
	_fins(8.0, 10.0, depth * 0.27, 58.0, 5.0, true, Tone.UNLIT)
	# The label.
	var label_x: float = depth * 0.36
	var label_w: float = depth * 0.56
	_raised(label_x, 9.0, label_w, 58.0, Tone.BONE, 1.5)
	_flat(label_x, 9.0, 7.0, 58.0, trim)
	_text(label_x + label_w / 2.0 + 3.0, 40.0, "%d" % int(part.num("capacity_w")), 22.0)
	_text(label_x + label_w / 2.0 + 3.0, 56.0, "W", 11.0)
	# One light for each 150 W. The row is not longer than the supply.
	var pips: int = clampi(roundi(part.num("capacity_w") / 150.0), 1, 12)
	var one: float = minf(9.0, (depth - 20.0) / float(pips))
	for pip: int in pips:
		_lamp(10.0 + float(pip) * one, 77.0, one - 2.5, 5.0, float(pip + 1) / float(pips) - 0.999 / float(pips),
				pip == pips - 1)


## A case with its side open: the shell, the dark inside, the floor above the power
## supply, the mesh of the front, and the feet.
func _case() -> void:
	var box: Vector2 = _size_mm()
	var floor_y: float = box.y - PartSizes.BASEMENT
	_flat(18.0, box.y, 44.0, 6.0, Tone.NIGHT_0)
	_flat(box.x - 70.0, box.y, 44.0, 6.0, Tone.NIGHT_0)
	_solid(0.0, 0.0, box.x, box.y, Tone.SHELL)
	_flat(9.0, 9.0, box.x - 40.0, box.y - 18.0, Tone.INSIDE)
	# The front: a mesh, with the fans behind it. A high case has more fans.
	_flat(box.x - 28.0, 6.0, 22.0, box.y - 12.0, Tone.GRAPHITE)
	_fins(box.x - 28.0, 6.0, 22.0, box.y - 12.0, 5.0, false)
	_fins(box.x - 28.0, 6.0, 22.0, box.y - 12.0, 5.5, true)
	for fan: int in int((floor_y - 24.0) / 132.0):
		_raised(box.x - 50.0, 24.0 + float(fan) * 132.0, 16.0, 120.0, Tone.GRAPHITE_HIGH, 0.0)
		_fins(box.x - 50.0, 24.0 + float(fan) * 132.0, 16.0, 120.0, 12.0, false)
	# The holes for the cables, beside the board.
	var board: Rect2 = PartSizes.place_in_case(part, "motherboard", 0)
	for hole: int in int((board.size.y - 20.0) / 74.0):
		_flat(board.end.x + 8.0, board.position.y + 12.0 + float(hole) * 74.0, 11.0, 50.0, Tone.NIGHT_0)
	# The floor above the power supply, and the bays of the drives.
	_flat(9.0, floor_y, box.x - 40.0, 6.0, Tone.SHELL)
	_line(9.0, floor_y + 6.0, box.x - 31.0, floor_y + 6.0)
	var bay: Rect2 = PartSizes.place_in_case(part, "storage", 0)
	_raised(bay.position.x - 6.0, floor_y + 12.0, bay.size.x + 12.0, PartSizes.BASEMENT - 24.0, Tone.BAY, 0.0)
	for index: int in PartSizes.BAYS:
		var y: float = bay.end.y + 3.0 + float(index) * PartSizes.BAY_PITCH
		_line(bay.position.x - 6.0, y, bay.end.x + 6.0, y, Tone.UNLIT)
	# The back: the brackets of the card slots, and one band of the color of the case.
	for slot: int in 7:
		_flat(2.0, board.position.y + 164.0 + float(slot) * PartSizes.SLOT_MM, 5.0, 16.0, Tone.STEEL_LOW)
	_flat(2.0, 30.0, 5.0, 140.0, Tone.STEEL_LOW)
	_flat(0.0, 0.0, box.x, 5.0, Tone.GRAPHITE)
	_flat(box.x - 90.0, 0.0, 40.0, 5.0, Palette.trim(part.id))
	_lamp(box.x - 40.0, 1.0, 8.0, 3.0)
	if not dark:
		_ink.frame(_r(0.0, 0.0, box.x, box.y), Tone.NIGHT_0, _thick)
