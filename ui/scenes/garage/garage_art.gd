class_name GarageArt
extends Control
## The full garage of style C, in the colors of one tone: the desk with the work computer,
## the rack, the workshop bench, and the breaker panel. Most places come from `GaragePlan`.
## The eye must find the machines first, then the workbench, then the small things. So the
## wall has bricks in a few places only, and most objects are plain shapes.

const BRICK: Vector2 = Vector2(30.0, 13.0)
## The items that show on the desk or beside it.
const DESK_ITEMS: Array[String] = ["desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor"]

var tone: GarageTone
## The shapes of the light that the machines put on the wall, and their colors.
var halos: Array[PackedVector2Array] = []
var halo_colors: Array[Color] = []

## False after a breaker trip: the lamp, the screen, and the house in the window are dark.
var power: bool = true
## The flat color of the sky, and the place of the sun in the window. No sun is (-1, -1).
var sky: Color = Tone.NIGHT_2
var sun: Vector2 = Vector2(-1.0, -1.0)
## The night shows the moon, the stars, and the light in the house of the mother.
var is_night: bool = true
## The hour that the clock on the wall shows.
var hour: int = 22
## The ids of the items of the player. The desk shows the ones of `DESK_ITEMS`.
var items: Array[String] = []:
	set(value):
		items = value.duplicate()
		queue_redraw()
## The wall and the floor that a wide or high window shows more: left, right, and top.
var spare: Vector3 = Vector3.ZERO

var _ink: Ink
var _t: GarageTone


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	paint(Ink.new(self))


## Draws the room. A test gives an ink with no canvas.
func paint(ink: Ink) -> void:
	_t = tone
	_ink = ink
	_ink.shift = tone.shift
	_wall()
	_window()
	_conduit()
	_breaker()
	_pegboard()
	_clock()
	for index: int in halos.size():
		_ink.fill(halos[index], halo_colors[index])
	_rack()
	_door_side()
	_desk()
	_lamp()
	_chair()


# ------------------------------------------------------------------- the helpers

## An object: a flat shape with a thick outline.
func _obj(points: PackedVector2Array, color: Color) -> void:
	_ink.fill(points, color)
	_ink.edge(points, _t.edge, Ink.THICK)


## A part of an object: a flat box with a thin outline.
func _part(rect: Rect2, color: Color) -> void:
	_ink.box(rect, color)
	_ink.frame(rect, _t.edge, Ink.THIN)


func _shade(points: PackedVector2Array) -> void:
	if _t.hatched:
		_ink.hatch(points, 3.5, 45.0, _t.shade, Ink.THIN)
	else:
		_ink.fill(points, _t.shade)


## Bricks that show where the plaster fell off. The ends of the rows are not equal.
func _bricks(area: Rect2, seed: int) -> void:
	var rows: int = int(area.size.y / BRICK.y)
	for row: int in rows:
		var y: float = area.position.y + float(row) * BRICK.y
		var start: float = area.position.x + floorf(GaragePlan.chance(seed, row) * 3.0) * BRICK.x / 2.0
		var end: float = area.end.x - floorf(GaragePlan.chance(seed + 7, row) * 3.0) * BRICK.x / 2.0
		_ink.line(Vector2(start, y), Vector2(end, y), _t.wall_line)
		_ink.line(Vector2(start, y + BRICK.y), Vector2(end, y + BRICK.y), _t.wall_line)
		var x: float = area.position.x + (BRICK.x / 2.0 if row % 2 == 1 else 0.0)
		while x <= end:
			if x >= start:
				_ink.line(Vector2(x, y), Vector2(x, y + BRICK.y), _t.wall_line)
			x += BRICK.x


# ------------------------------------------------------------------- the room

func _wall() -> void:
	var wide: float = 1296.0 + spare.x + spare.y
	_ink.box(Rect2(-8.0 - spare.x, -64.0 - spare.z, wide, 618.0 + spare.z), _t.wall)
	_bricks(Rect2(0.0, 26.0, 150.0, 52.0), 3)
	_bricks(Rect2(330.0, 104.0, 180.0, 52.0), 5)
	_bricks(Rect2(660.0, 92.0, 150.0, 78.0), 8)
	_bricks(Rect2(0.0, 398.0, 60.0, 117.0), 11)
	_bricks(Rect2(1080.0, 52.0, 180.0, 65.0), 14)
	# One brick is from a different house, and one brick is gone.
	_ink.box(Rect2(406.0, 118.0, 28.0, 11.0), _t.tool)
	_ink.box(Rect2(705.0, 131.0, 30.0, 13.0), _t.wall_line)
	# A crack in the plaster.
	_ink.edge(PackedVector2Array([
		Vector2(586.0, -8.0), Vector2(580.0, 18.0), Vector2(589.0, 37.0), Vector2(583.0, 52.0),
		Vector2(592.0, 74.0),
	]), _t.wall_line, Ink.THIN, false)
	_ink.line(Vector2(589.0, 37.0), Vector2(600.0, 44.0), _t.wall_line)
	_ink.box(Rect2(-8.0 - spare.x, GaragePlan.BASE_Y, wide, 24.0), _t.body)
	_ink.line(Vector2(-spare.x, GaragePlan.BASE_Y), Vector2(1280.0 + spare.y, GaragePlan.BASE_Y), _t.fine)
	_ink.box(Rect2(-8.0 - spare.x, GaragePlan.FLOOR_Y, wide, 118.0), _t.floor)
	_ink.line(Vector2(-spare.x, GaragePlan.FLOOR_Y), Vector2(1280.0 + spare.y, GaragePlan.FLOOR_Y), _t.floor_line)
	for joint: Vector2 in [Vector2(150.0, 84.0), Vector2(470.0, 452.0), Vector2(780.0, 822.0)]:
		_ink.line(Vector2(joint.x, GaragePlan.FLOOR_Y), Vector2(joint.y, 664.0), _t.floor_line)
	# Oil of the lawnmower.
	_ink.fill(Ink.oval(Vector2(1168.0, 606.0), Vector2(30.0, 6.0)), _t.floor_line)
	_ink.fill(Ink.oval(Vector2(1126.0, 616.0), Vector2(7.0, 2.5)), _t.floor_line)


func _window() -> void:
	var w: Rect2 = GaragePlan.WINDOW
	_obj(Ink.corners(w.grow(7.0)), _t.body)
	_ink.box(w, sky)
	if is_night:
		_ink.disc(Vector2(w.position.x + 88.0, w.position.y + 34.0), 12.0, _t.light)
		_ink.disc(Vector2(w.position.x + 94.0, w.position.y + 30.0), 11.0, sky)
		for star: Vector2 in [Vector2(22.0, 20.0), Vector2(48.0, 44.0), Vector2(104.0, 70.0), Vector2(30.0, 62.0)]:
			_ink.box(Rect2(w.position + star, Vector2(2.0, 2.0)), _t.light)
	elif sun.x >= 0.0:
		_ink.disc(w.position + sun * w.size, 11.0, Tone.SPOT)
	# The house of the mother. One window has light.
	var low: float = w.end.y
	_ink.fill(PackedVector2Array([
		Vector2(w.position.x, low), Vector2(w.position.x, low - 32.0),
		Vector2(w.position.x + 30.0, low - 52.0), Vector2(w.position.x + 64.0, low - 32.0),
		Vector2(w.position.x + 64.0, low - 18.0), Vector2(w.end.x, low - 18.0), Vector2(w.end.x, low),
	]), _t.body)
	_ink.box(Rect2(w.position.x + 44.0, low - 56.0, 8.0, 18.0), _t.body)
	if power and is_night:
		_ink.box(Rect2(w.position.x + 16.0, low - 26.0, 9.0, 11.0), _t.spot)
	if _t.hatched:
		_ink.edge(PackedVector2Array([
			Vector2(w.position.x, low - 32.0), Vector2(w.position.x + 30.0, low - 52.0),
			Vector2(w.position.x + 64.0, low - 32.0), Vector2(w.position.x + 64.0, low - 18.0),
			Vector2(w.end.x, low - 18.0),
		]), _t.edge, Ink.THIN, false)
	_ink.box(Rect2(w.position.x + w.size.x / 2.0 - 2.0, w.position.y, 4.0, w.size.y), _t.body)
	_ink.box(Rect2(w.position.x, w.position.y + 60.0, w.size.x, 4.0), _t.body)
	_ink.frame(w, _t.edge, Ink.THIN)
	_obj(Ink.corners(Rect2(w.position.x - 12.0, w.end.y + 7.0, w.size.x + 24.0, 7.0)), _t.body)


func _conduit() -> void:
	_part(Rect2(34.0, 76.0, 4.0, 220.0), _t.body)
	_part(Rect2(34.0, 76.0, 164.0, 4.0), _t.body)
	for clamp: Rect2 in [Rect2(31.0, 130.0, 10.0, 5.0), Rect2(31.0, 232.0, 10.0, 5.0),
			Rect2(112.0, 73.0, 5.0, 10.0)]:
		_part(clamp, _t.body)


func _breaker() -> void:
	var b: Rect2 = GaragePlan.BREAKER
	_obj(Ink.corners(b), _t.body)
	_ink.frame(b.grow(-4.0), _t.fine, Ink.THIN)
	var slot: Rect2 = Rect2(b.position.x + 15.0, b.position.y + 22.0, 14.0, 26.0)
	_ink.frame(slot, _t.fine, Ink.THIN)
	# The lever is up when the power is on. After a trip it is down, and the light is red.
	_ink.box(Rect2(slot.position.x + 2.0, slot.position.y + (2.0 if power else 13.0), 10.0, 11.0), _t.fine)
	_ink.disc(GaragePlan.BREAKER_LIGHT - Vector2(0.0, 2.0), 2.5 if power else 3.5,
			_t.light if power else Tone.RED)
	# The limit, in the hand of the owner, on a piece of tape.
	var tape: Rect2 = Rect2(b.position.x + 3.0, b.end.y - 18.0, 37.0, 13.0)
	_ink.tilt(tape.get_center(), -4.0)
	_ink.box(tape, Tone.BONE if not _t.hatched else Tone.PAPER)
	if _t.hatched:
		_ink.frame(tape, _t.edge, Ink.THIN)
	_ink.text(ArtFonts.hand(), tape.position + Vector2(4.0, 11.0), "16 A", 12, Tone.NIGHT_0)
	_ink.upright()


func _pegboard() -> void:
	var p: Rect2 = GaragePlan.PEGBOARD
	_obj(Ink.corners(p), _t.body)
	var y: float = p.position.y + 9.0
	while y < p.end.y - 4.0:
		var x: float = p.position.x + 9.0
		while x < p.end.x - 4.0:
			_ink.disc(Vector2(x, y), 1.0, _t.wall)
			x += 11.0
		y += 11.0
	# A hammer.
	_part(Rect2(228.0, 177.0, 6.0, 62.0), _t.tool)
	_obj(PackedVector2Array([
		Vector2(216.0, 166.0), Vector2(244.0, 166.0), Vector2(250.0, 172.0), Vector2(244.0, 177.0),
		Vector2(216.0, 177.0),
	]), _t.tool)
	# A wrench.
	_part(Rect2(258.0, 178.0, 6.0, 50.0), _t.tool)
	_ink.fill(PackedVector2Array([
		Vector2(252.0, 164.0), Vector2(257.0, 164.0), Vector2(257.0, 172.0), Vector2(265.0, 172.0),
		Vector2(265.0, 164.0), Vector2(270.0, 164.0), Vector2(270.0, 179.0), Vector2(252.0, 179.0),
	]), _t.tool)
	_ink.disc(Vector2(261.0, 232.0), 7.0, _t.tool)
	_ink.disc(Vector2(261.0, 232.0), 3.0, _t.body)
	if _t.hatched:
		_ink.ring(Vector2(261.0, 232.0), 7.0, _t.edge)
		_ink.ring(Vector2(261.0, 232.0), 3.0, _t.edge)
		_ink.edge(PackedVector2Array([
			Vector2(252.0, 164.0), Vector2(257.0, 164.0), Vector2(257.0, 172.0), Vector2(265.0, 172.0),
			Vector2(265.0, 164.0), Vector2(270.0, 164.0), Vector2(270.0, 179.0), Vector2(252.0, 179.0),
		]), _t.edge, Ink.THIN)
	# Pliers.
	for arm: PackedVector2Array in [
		PackedVector2Array([Vector2(281.0, 166.0), Vector2(285.0, 166.0), Vector2(296.0, 236.0), Vector2(290.0, 236.0)]),
		PackedVector2Array([Vector2(295.0, 166.0), Vector2(291.0, 166.0), Vector2(280.0, 236.0), Vector2(286.0, 236.0)]),
	]:
		_ink.fill(arm, _t.tool)
		if _t.hatched:
			_ink.edge(arm, _t.edge, Ink.THIN)
	_ink.disc(Vector2(288.0, 197.0), 2.5, _t.body)
	# The place of the screwdriver. Somebody took it, and left a note.
	var chalk: Color = _t.light if not _t.hatched else _t.edge
	_ink.dashes(PackedVector2Array([
		Vector2(304.0, 164.0), Vector2(316.0, 164.0), Vector2(316.0, 196.0), Vector2(311.5, 200.0),
		Vector2(311.5, 234.0), Vector2(308.5, 234.0), Vector2(308.5, 200.0), Vector2(304.0, 196.0),
		Vector2(304.0, 164.0),
	]), chalk, 1.2, 3.0, 2.5)
	_ink.box(Rect2(303.0, 158.0, 2.0, 5.0), _t.tool)
	_ink.box(Rect2(315.0, 158.0, 2.0, 5.0), _t.tool)
	var note: Rect2 = Rect2(294.0, 238.0, 27.0, 18.0)
	_ink.tilt(note.get_center(), -7.0)
	_ink.box(note, Tone.BONE if not _t.hatched else Tone.PAPER)
	if _t.hatched:
		_ink.frame(note, _t.edge, Ink.THIN)
	_ink.text(ArtFonts.hand(), note.position + Vector2(3.0, 14.0), "IOU", 13, Tone.NIGHT_0)
	_ink.disc(Vector2(note.get_center().x, note.position.y + 2.5), 1.5, Tone.NIGHT_0)
	_ink.upright()


func _clock() -> void:
	var c: Vector2 = GaragePlan.CLOCK
	var r: float = GaragePlan.CLOCK_RADIUS
	_ink.disc(c, r, _t.tool)
	_ink.ring(c, r - 1.5, _t.edge, 3.5)
	for tick: int in 12:
		var way: Vector2 = Vector2.from_angle(float(tick) * TAU / 12.0)
		_ink.line(c + way * (r - 9.0), c + way * (r - 5.0), _t.edge, 2.0 if tick % 3 == 0 else Ink.THIN)
	# The clock shows the full hour.
	_ink.line(c, c + Vector2.from_angle(float(hour % 12) / 12.0 * TAU - PI / 2.0) * 11.0, _t.edge, 3.0)
	_ink.line(c, c + Vector2.from_angle(-PI / 2.0) * 17.0, _t.edge, 1.8)
	_ink.disc(c - _ink.shift, 2.0, _t.edge)


func _rack() -> void:
	var r: Rect2 = GaragePlan.RACK
	_ink.line(r.position + Vector2(5.0, 8.0), r.end - Vector2(5.0, 0.0), _t.body, 2.0)
	_ink.line(Vector2(r.end.x - 5.0, r.position.y + 8.0), Vector2(r.position.x + 5.0, r.end.y), _t.body, 2.0)
	# The top shelf: a toolbox, tape, and a box with its top side down.
	_part(Rect2(392.0, 180.0, 64.0, 26.0), _t.body)
	_ink.line(Vector2(392.0, 187.0), Vector2(456.0, 187.0), _t.fine)
	_ink.edge(PackedVector2Array([
		Vector2(410.0, 180.0), Vector2(414.0, 171.0), Vector2(434.0, 171.0), Vector2(438.0, 180.0),
	]), _t.edge, 2.5, false)
	_ink.box(Rect2(421.0, 189.0, 6.0, 4.0), _t.fine)
	_ink.disc(Vector2(482.0, 194.0), 12.0, _t.body)
	_ink.disc(Vector2(482.0, 194.0), 5.0, _t.wall)
	_ink.ring(Vector2(482.0, 194.0), 8.5, _t.fine)
	if _t.hatched:
		_ink.ring(Vector2(482.0, 194.0), 12.0, _t.edge)
		_ink.ring(Vector2(482.0, 194.0), 5.0, _t.edge)
	var carton: Rect2 = Rect2(694.0, 152.0, 74.0, 54.0)
	_obj(Ink.corners(carton), _t.body)
	_ink.line(Vector2(726.0, 152.0), Vector2(726.0, 206.0), _t.fine)
	_ink.line(Vector2(736.0, 152.0), Vector2(736.0, 206.0), _t.fine)
	for arrow: float in [706.0, 752.0]:
		_ink.line(Vector2(arrow, 166.0), Vector2(arrow, 186.0), _t.fine, 1.5)
		_ink.edge(PackedVector2Array([
			Vector2(arrow - 4.0, 181.0), Vector2(arrow, 187.0), Vector2(arrow + 4.0, 181.0),
		]), _t.fine, 1.5, false)
	# A cable on a hook, in the place of a machine that is not there yet.
	_ink.box(Rect2(796.0, 226.0, 3.0, 9.0), _t.body)
	for loop: Vector2 in [Vector2(15.0, 30.0), Vector2(12.0, 27.0), Vector2(18.0, 33.0)]:
		_ink.edge(Ink.oval(Vector2(797.5, 232.0 + loop.y), loop), _t.body, 1.6, false)
	_ink.box(Rect2(792.0, 262.0, 11.0, 4.0), _t.fine)
	# The frame.
	for post: float in [r.position.x, r.end.x - GaragePlan.POST]:
		_part(Rect2(post, r.position.y, GaragePlan.POST, r.size.y), _t.body)
		var hole: float = r.position.y + 14.0
		while hole < r.end.y - 6.0:
			_ink.box(Rect2(post + 4.0, hole, 2.0, 4.0), _t.wall)
			hole += 15.0
	for shelf: float in [r.position.y, GaragePlan.SHELVES[0], GaragePlan.SHELVES[1]]:
		_part(Rect2(r.position.x, shelf, r.size.x, GaragePlan.SHELF_THICK), _t.body)
		_ink.line(Vector2(r.position.x, shelf + 1.0), Vector2(r.end.x, shelf + 1.0), _t.fine)
	# A box on the low shelf. The owner is not sure what is in it.
	var box: Rect2 = Rect2(738.0, 472.0, 84.0, 46.0)
	_obj(Ink.corners(box), _t.body)
	_ink.line(Vector2(738.0, 482.0), Vector2(822.0, 482.0), _t.fine)
	_ink.line(Vector2(776.0, 472.0), Vector2(776.0, 482.0), _t.fine)
	var label: Rect2 = Rect2(750.0, 490.0, 52.0, 17.0)
	_ink.tilt(label.get_center(), 3.0)
	_ink.box(label, Tone.BONE if not _t.hatched else Tone.PAPER)
	if _t.hatched:
		_ink.frame(label, _t.edge, Ink.THIN)
	_ink.text(ArtFonts.hand(), label.position + Vector2(4.0, 13.5), "parts?", 13, Tone.NIGHT_0)
	_ink.upright()


## The desk with the work computer. The things that the player bought stand on it.
func _desk() -> void:
	var top: float = GaragePlan.BENCH_TOP_Y
	_shade(Ink.corners(Rect2(74.0, top + 24.0, 244.0, 60.0)))
	# The tower of the computer, below the desk.
	_obj(Ink.corners(Rect2(270.0, 476.0, 34.0, 78.0)), _t.body)
	_ink.line(Vector2(275.0, 486.0), Vector2(299.0, 486.0), _t.fine)
	_ink.line(Vector2(275.0, 492.0), Vector2(299.0, 492.0), _t.fine)
	_ink.box(Rect2(276.0, 500.0, 5.0, 3.0), _t.spot if power else _t.fine)
	# The monitor.
	var m: Rect2 = Rect2(212.0, 364.0, 108.0, 78.0)
	var s: Rect2 = Rect2(220.0, 371.0, 92.0, 60.0)
	_part(Rect2(246.0, top - 5.0, 40.0, 5.0), _t.body)
	_obj(Ink.corners(m), _t.body)
	if power:
		# The desktop of Shutters 99, very small.
		_ink.box(s, Shutters.WALL)
		_ink.box(Rect2(s.position, Vector2(s.size.x, 5.0)), Shutters.GRAY)
		_ink.box(Rect2(s.position.x, s.end.y - 5.0, s.size.x, 5.0), Shutters.GRAY)
		_ink.box(Rect2(s.position + Vector2(18.0, 11.0), Vector2(48.0, 36.0)), Shutters.GRAY)
		_ink.box(Rect2(s.position + Vector2(18.0, 11.0), Vector2(48.0, 5.0)), Tone.BLUE)
		_ink.box(Rect2(s.position + Vector2(52.0, 22.0), Vector2(30.0, 20.0)), Shutters.GRAY)
		_ink.box(Rect2(s.position + Vector2(52.0, 22.0), Vector2(30.0, 4.0)), Tone.BLUE)
		for icon: int in 4:
			_ink.box(Rect2(s.position + Vector2(4.0, 9.0 + float(icon) * 10.0), Vector2(6.0, 6.0)), Tone.BONE)
	else:
		_ink.box(s, Tone.NIGHT_0)
		_ink.line(s.position + Vector2(8.0, 22.0), s.position + Vector2(24.0, 6.0), _t.fine)
		_ink.line(s.position + Vector2(8.0, 30.0), s.position + Vector2(32.0, 6.0), _t.fine)
	_ink.frame(s, _t.edge, Ink.THIN)
	_ink.box(Rect2(m.end.x - 12.0, m.end.y - 7.0, 4.0, 3.0), _t.spot if power else _t.fine)
	# A desk plant and a coffee machine, if the player bought them.
	if items.has("desk_plant"):
		_ink.fill(PackedVector2Array([Vector2(72.0, 430.0), Vector2(90.0, 430.0), Vector2(87.0, 446.0), Vector2(75.0, 446.0)]), _t.top)
		for leaf: PackedVector2Array in [
			PackedVector2Array([Vector2(80.0, 430.0), Vector2(68.0, 410.0), Vector2(76.0, 414.0)]),
			PackedVector2Array([Vector2(81.0, 430.0), Vector2(80.0, 400.0), Vector2(86.0, 412.0)]),
			PackedVector2Array([Vector2(82.0, 430.0), Vector2(96.0, 408.0), Vector2(91.0, 420.0)]),
		]:
			_ink.fill(leaf, _t.tool)
			_ink.edge(leaf, _t.edge, Ink.THIN)
	if items.has("desk_coffee"):
		_obj(Ink.corners(Rect2(104.0, 404.0, 30.0, 42.0)), _t.body)
		_ink.box(Rect2(108.0, 409.0, 22.0, 8.0), _t.fine)
		_part(Rect2(111.0, 428.0, 14.0, 14.0), _t.top)
		_ink.box(Rect2(126.0, 420.0, 3.0, 3.0), _t.spot if power else _t.fine)
	# A cup, the keyboard, and the mouse. The loud keyboard is higher and dark.
	_ink.arc(Vector2(166.0, 438.0), 4.0, -PI / 2.0, PI / 2.0, _t.edge, 2.0)
	_part(Rect2(152.0, 430.0, 14.0, 16.0), _t.top)
	if items.has("desk_keyboard"):
		_part(Rect2(183.0, 436.0, 68.0, 10.0), _t.body)
		for key: int in 9:
			_ink.box(Rect2(186.0 + float(key) * 7.0, 438.0, 5.0, 4.0), _t.top)
		_ink.box(Rect2(242.0, 438.0, 6.0, 4.0), _t.spot if power else _t.fine)
	else:
		_part(Rect2(186.0, 440.0, 62.0, 6.0), _t.top)
	_part(Rect2(292.0, 441.0, 11.0, 5.0), _t.top)
	# The second monitor stands in front of the first one, at the right end of the desk.
	if items.has("desk_monitor"):
		var second: Rect2 = Rect2(304.0, 410.0, 38.0, 28.0)
		var glass: Rect2 = Rect2(307.0, 413.0, 32.0, 20.0)
		_part(Rect2(319.0, 438.0, 8.0, 5.0), _t.body)
		_part(Rect2(312.0, 443.0, 22.0, 3.0), _t.body)
		_obj(Ink.corners(second), _t.body)
		if power:
			_ink.box(glass, Shutters.WALL)
			_ink.box(Rect2(glass.position + Vector2(5.0, 4.0), Vector2(20.0, 11.0)), Shutters.GRAY)
			_ink.box(Rect2(glass.position + Vector2(5.0, 4.0), Vector2(20.0, 3.0)), Tone.BLUE)
			_ink.box(Rect2(glass.position.x, glass.end.y - 3.0, glass.size.x, 3.0), Shutters.GRAY)
		else:
			_ink.box(glass, Tone.NIGHT_0)
		_ink.frame(glass, _t.edge, Ink.THIN)
	# The desk.
	_obj(Ink.corners(Rect2(56.0, top, 280.0, 10.0)), _t.top)
	_part(Rect2(62.0, top + 10.0, 268.0, 14.0), _t.body)
	_part(Rect2(62.0, top + 24.0, 12.0, 84.0), _t.body)
	_part(Rect2(318.0, top + 24.0, 12.0, 84.0), _t.body)
	_part(Rect2(76.0, top + 24.0, 72.0, 28.0), _t.body)
	_ink.line(Vector2(100.0, top + 38.0), Vector2(124.0, top + 38.0), _t.fine, 2.0)
	_obj(Ink.corners(Rect2(196.0, 508.0, 50.0, 46.0)), _t.body)
	_ink.line(Vector2(218.0, 508.0), Vector2(218.0, 554.0), _t.fine)
	_ink.line(Vector2(224.0, 508.0), Vector2(224.0, 554.0), _t.fine)
	_shade(PackedVector2Array([
		Vector2(56.0, 554.0), Vector2(336.0, 554.0), Vector2(352.0, 567.0), Vector2(42.0, 567.0),
	]))


func _lamp() -> void:
	_ink.line(Vector2(196.0, 80.0), Vector2(196.0, 300.0), _t.edge, 1.6)
	_part(Rect2(191.0, 297.0, 10.0, 7.0), _t.body)
	_ink.fill(Ink.oval(Vector2(196.0, 333.0), Vector2(6.5, 6.5), 0.0, PI, 10), _t.light if power else _t.tool)
	_obj(PackedVector2Array([
		Vector2(186.0, 304.0), Vector2(206.0, 304.0), Vector2(232.0, 330.0), Vector2(160.0, 330.0),
	]), _t.tool)
	if power:
		_ink.box(Rect2(162.0, 329.0, 68.0, 4.0), _t.spot)
	# The enamel has a chip.
	_ink.fill(PackedVector2Array([Vector2(214.0, 316.0), Vector2(221.0, 321.0), Vector2(215.0, 323.0)]), _t.body)


## The seat of the player, away from the desk. It is a paint bucket until the player buys
## the good chair.
func _chair() -> void:
	_shade(Ink.oval(Vector2(160.0, 645.0), Vector2(42.0, 5.0)))
	if not items.has("desk_chair"):
		_bucket()
		return
	_ink.line(Vector2(160.0, 540.0), Vector2(160.0, 626.0), _t.edge, 4.0)
	_ink.line(Vector2(126.0, 641.0), Vector2(160.0, 624.0), _t.edge, 3.5)
	_ink.line(Vector2(194.0, 641.0), Vector2(160.0, 624.0), _t.edge, 3.5)
	_ink.line(Vector2(160.0, 643.0), Vector2(160.0, 624.0), _t.edge, 3.5)
	for wheel: float in [126.0, 160.0, 194.0]:
		_ink.disc(Vector2(wheel, 643.0), 3.5, _t.edge)
	_ink.line(Vector2(128.0, 534.0), Vector2(124.0, 500.0), _t.edge, 3.5)
	_obj(Ink.corners(Rect2(114.0, 452.0, 13.0, 52.0)), _t.body)
	# The arm of the chair.
	_ink.line(Vector2(168.0, 530.0), Vector2(168.0, 512.0), _t.edge, 3.0)
	_part(Rect2(146.0, 507.0, 34.0, 6.0), _t.top)
	_obj(Ink.corners(Rect2(122.0, 530.0, 74.0, 10.0)), _t.top)


## A paint bucket with its bottom up. Paint ran down its side a long time ago.
func _bucket() -> void:
	_obj(PackedVector2Array([
		Vector2(140.0, 598.0), Vector2(180.0, 598.0), Vector2(186.0, 642.0), Vector2(134.0, 642.0),
	]), _t.body)
	_ink.fill(PackedVector2Array([
		Vector2(140.0, 598.0), Vector2(180.0, 598.0), Vector2(181.0, 606.0), Vector2(172.0, 606.0),
		Vector2(171.0, 620.0), Vector2(165.0, 620.0), Vector2(164.0, 606.0), Vector2(152.0, 606.0),
		Vector2(151.0, 612.0), Vector2(146.0, 612.0), Vector2(145.0, 606.0), Vector2(139.0, 606.0),
	]), _t.top)
	_ink.line(Vector2(140.0, 598.0), Vector2(180.0, 598.0), _t.edge, Ink.THICK)
	_part(Rect2(132.0, 639.0, 56.0, 5.0), _t.body)
	# The handle hangs down.
	_ink.arc(Vector2(160.0, 612.0), 22.0, 0.35, PI - 0.35, _t.fine, 1.6)


## The right side of the garage: the large door, the workshop bench, and the lawnmower.
func _door_side() -> void:
	var door: Rect2 = Rect2(896.0, 176.0, 316.0, 354.0)
	_ink.frame(door, _t.wall_line, 3.0)
	for panel: int in 4:
		var y: float = door.position.y + door.size.y * float(panel + 1) / 5.0
		_ink.line(Vector2(door.position.x, y), Vector2(door.end.x, y), _t.wall_line)
	_ink.box(Rect2(1040.0, 496.0, 28.0, 5.0), _t.wall_line)
	var top: float = 462.0
	_shade(Ink.corners(Rect2(930.0, top + 22.0, 240.0, 46.0)))
	# The drawing board with the blueprint.
	var board: PackedVector2Array = PackedVector2Array([
		Vector2(934.0, top), Vector2(1046.0, top), Vector2(1036.0, 372.0), Vector2(944.0, 372.0),
	])
	_obj(board, _t.body)
	var sheet: PackedVector2Array = PackedVector2Array([
		Vector2(942.0, top - 8.0), Vector2(1038.0, top - 8.0), Vector2(1030.0, 380.0), Vector2(950.0, 380.0),
	])
	_ink.fill(sheet, Tone.BLUE if power else Tone.NIGHT_2)
	_ink.edge(PackedVector2Array([
		Vector2(962.0, 438.0), Vector2(1004.0, 438.0), Vector2(1001.0, 394.0), Vector2(965.0, 394.0),
	]), Tone.PAPER, Ink.THIN)
	_ink.line(Vector2(966.0, 418.0), Vector2(1000.0, 418.0), Tone.PAPER)
	_ink.line(Vector2(1012.0, 444.0), Vector2(1030.0, 444.0), Tone.PAPER)
	_ink.line(Vector2(1012.0, 438.0), Vector2(1029.0, 438.0), Tone.PAPER)
	# A case that lies open, a small lamp, and the vise.
	_obj(Ink.corners(Rect2(1060.0, 440.0, 76.0, 22.0)), _t.body)
	_ink.line(Vector2(1066.0, 446.0), Vector2(1130.0, 446.0), _t.fine)
	_ink.box(Rect2(1072.0, 450.0, 20.0, 8.0), _t.fine)
	_ink.edge(PackedVector2Array([
		Vector2(1168.0, top), Vector2(1160.0, 424.0), Vector2(1128.0, 396.0),
	]), _t.edge, 2.2, false)
	_obj(PackedVector2Array([
		Vector2(1102.0, 398.0), Vector2(1126.0, 388.0), Vector2(1132.0, 400.0), Vector2(1106.0, 410.0),
	]), _t.tool)
	_ink.line(Vector2(1105.0, 407.0), Vector2(1130.0, 398.0), _t.spot if power else _t.fine, 2.5)
	_part(Rect2(1160.0, top - 5.0, 18.0, 5.0), _t.body)
	_part(Rect2(1184.0, 438.0, 8.0, 24.0), _t.body)
	_part(Rect2(1198.0, 444.0, 8.0, 18.0), _t.body)
	_ink.line(Vector2(1206.0, 450.0), Vector2(1220.0, 450.0), _t.edge, 2.0)
	_ink.line(Vector2(1220.0, 444.0), Vector2(1220.0, 456.0), _t.edge, 2.0)
	# The bench.
	_obj(Ink.corners(Rect2(916.0, top, 296.0, 9.0)), _t.top)
	_part(Rect2(922.0, top + 9.0, 284.0, 13.0), _t.body)
	_part(Rect2(922.0, top + 22.0, 11.0, 70.0), _t.body)
	_part(Rect2(1195.0, top + 22.0, 11.0, 70.0), _t.body)
	_part(Rect2(933.0, 522.0, 262.0, 6.0), _t.body)
	_obj(Ink.corners(Rect2(948.0, 498.0, 62.0, 24.0)), _t.body)
	_ink.line(Vector2(948.0, 505.0), Vector2(1010.0, 505.0), _t.fine)
	_ink.edge(PackedVector2Array([
		Vector2(968.0, 498.0), Vector2(971.0, 491.0), Vector2(987.0, 491.0), Vector2(990.0, 498.0),
	]), _t.edge, 2.5, false)
	_shade(PackedVector2Array([
		Vector2(916.0, 554.0), Vector2(1212.0, 554.0), Vector2(1226.0, 566.0), Vector2(904.0, 566.0),
	]))
	# The lawnmower. It is in all pictures of the garage.
	_ink.edge(PackedVector2Array([Vector2(1262.0, 516.0), Vector2(1284.0, 440.0)]), _t.edge, 3.0, false)
	_obj(Ink.corners(Rect2(1236.0, 498.0, 34.0, 20.0)), _t.body)
	_ink.line(Vector2(1240.0, 505.0), Vector2(1266.0, 505.0), _t.fine)
	_ink.box(Rect2(1244.0, 492.0, 8.0, 6.0), _t.body)
	_obj(Ink.corners(Rect2(1216.0, 518.0, 72.0, 20.0)), _t.body)
	_ink.line(Vector2(1216.0, 519.0), Vector2(1280.0, 519.0), _t.fine)
	_ink.disc(Vector2(1232.0, 544.0), 10.0, _t.edge)
	_ink.ring(Vector2(1232.0, 544.0), 9.0, _t.fine)
	_ink.disc(Vector2(1232.0, 544.0), 3.0, _t.fine)
