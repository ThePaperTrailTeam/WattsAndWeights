class_name DeskArt
extends Control
## The picture of the work computer: the monitor on the desk. `screen_rect` tells where the
## glass is. `OsDesktop` draws all that is on it, and here the glass is only dark.
##
## The desk has a mug, a keyboard, and a mouse. Each desk item that the player owns stands
## at its own place: `place` gives it. The chair is not here, because the player sits in it.

const K0: Color = Tone.NIGHT_0
const CASE: Color = Color("cfc8b2")
const CASE_LOW: Color = Color("a59e88")
const COFFEE: Color = Color("5a3b22")
const LEAF: Color = Color("4a7a5c")
const LEAF_LOW: Color = Color("2f5a43")
## The height of the desk and of the frame of the monitor below the screen.
const BELOW: float = 128.0
const DESK: float = 86.0
## The items that stand on the desk, in the order in which the desk draws them.
const ON_DESK: Array[String] = ["desk_plant", "desk_coffee", "desk_monitor"]
const LOUD_KEYBOARD: String = "desk_keyboard"
## The share of black in each color after a breaker trip.
const TRIP_SHADE: float = 0.62

## True while the computer has no power.
var is_dark: bool = false:
	set(value):
		if value != is_dark:
			is_dark = value
			queue_redraw()
## The ids of all items of the player. The desk shows the ones that stand on it.
var items: Array[String] = []:
	set(value):
		var before: Array[String] = things()
		items = value.duplicate()
		if things() != before:
			changes += 1
			queue_redraw()
## The second monitor shows a small window in the colors of this scheme.
var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		queue_redraw()
## The number of times that the things on the desk changed. A test reads it.
var changes: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## The glass of the monitor in a window of this size.
static func screen_rect(room: Vector2) -> Rect2:
	return Rect2(StatusSkin.SCREEN_X, StatusSkin.SCREEN_Y, room.x - StatusSkin.SCREEN_X * 2.0,
			room.y - StatusSkin.SCREEN_Y - BELOW)


## The sticker on the frame of the monitor. It and the buttons leave the two ends of the frame
## free for the desk items.
static func sticker_rect(room: Vector2) -> Rect2:
	return Rect2(262.0, room.y - 120.0, 144.0, 22.0)


## The place of one thing on the desk in a window of this size: `mug`, `keyboard`, `mouse`,
## or the id of a desk item. A thing that is not on the desk has an empty place.
static func place(thing: String, room: Vector2) -> Rect2:
	var middle: float = room.x / 2.0
	match thing:
		"desk_plant":
			return Rect2(12.0, room.y - 124.0, 136.0, 124.0)
		"desk_coffee":
			return Rect2(158.0, room.y - 108.0, 88.0, 104.0)
		"mug":
			return Rect2(252.0, room.y - 72.0, 86.0, 72.0)
		"keyboard", "desk_keyboard":
			return Rect2(middle - 280.0, room.y - 84.0, 560.0, 90.0)
		"mouse":
			return Rect2(middle + 290.0, room.y - 84.0, 66.0, 90.0)
		"desk_monitor":
			return Rect2(room.x - 152.0, room.y - 124.0, 196.0, 120.0)
	return Rect2()


## The things that the desk shows now, in the order in which it draws them.
func things() -> Array[String]:
	var shown: Array[String] = ["mug", LOUD_KEYBOARD if items.has(LOUD_KEYBOARD) else "keyboard", "mouse"]
	for id: String in ON_DESK:
		if items.has(id):
			shown.append(id)
	return shown


func _draw() -> void:
	paint(Ink.new(self))


func paint(ink: Ink) -> void:
	var screen: Rect2 = screen_rect(size)
	ink.box(Rect2(Vector2.ZERO, size), Tone.NIGHT_1)
	_monitor(ink)
	if is_dark:
		ink.box(screen, Shutters.GLASS_OFF)
		# The light of the room makes two hard lines on the dark glass.
		for step: int in 2:
			var x: float = screen.end.x - 150.0 + float(step) * 26.0
			ink.line(Vector2(x, screen.end.y - 40.0), Vector2(x + 70.0, screen.end.y - 110.0),
					Tone.NIGHT_2, 2.0)
	ink.frame(screen.grow(1.0), K0, 2.5)
	_desk(ink)
	for thing: String in things():
		var at: Rect2 = place(thing, size)
		match thing:
			"mug":
				_mug(ink, at)
			"keyboard":
				_keyboard(ink, at)
			"desk_keyboard":
				_loud_keyboard(ink, at)
			"mouse":
				_mouse(ink, at)
			"desk_plant":
				_plant(ink, at)
			"desk_coffee":
				_coffee(ink, at)
			"desk_monitor":
				_second_monitor(ink, at)


## The color of a thing on the desk. After a trip, only a little light comes from the room.
func _c(color: Color) -> Color:
	return color.lerp(K0, TRIP_SHADE) if is_dark else color


func _monitor(ink: Ink) -> void:
	var box: Rect2 = Rect2(10.0, -10.0, size.x - 20.0, size.y - DESK + 10.0)
	ink.box(box, _c(CASE))
	ink.box(Rect2(box.position.x, box.end.y - 8.0, box.size.x, 8.0), _c(CASE_LOW))
	ink.frame(box, K0, 2.5)
	var sticker: Rect2 = sticker_rect(size)
	var y: float = sticker.position.y
	ink.box(sticker, _c(Metal.PLATE))
	ink.frame(sticker, K0, 1.0)
	if not is_dark:
		Shutters.mark(ink, sticker.position + Vector2(5.0, 3.0), 16.0)
	ink.text(ArtFonts.head(), sticker.position + Vector2(24.0, 16.0), "MADE FOR SHUTTERS 99", 11, K0)
	for key: int in 4:
		var knob: Rect2 = Rect2(size.x - 374.0 + float(key) * 26.0, y + 6.0, 18.0, 9.0)
		ink.box(knob, _c(CASE_LOW))
		ink.frame(knob, K0, 1.0)
	var power: Rect2 = Rect2(size.x - 234.0, y + 2.0, 30.0, 16.0)
	ink.box(power, _c(CASE_LOW))
	ink.frame(power, K0, 1.2)
	var light: Rect2 = Rect2(size.x - 192.0, y + 7.0, 8.0, 6.0)
	ink.box(light, Tone.UNLIT if is_dark else Tone.SPOT)
	ink.frame(light, K0, 1.0)


func _desk(ink: Ink) -> void:
	var top: float = size.y - DESK
	var middle: float = size.x / 2.0
	ink.box(Rect2(0.0, top, size.x, DESK), Tone.NIGHT_1)
	if not is_dark:
		# The light of the screen on the desk: one hard shape.
		ink.fill(PackedVector2Array([
			Vector2(150.0, top), Vector2(size.x - 150.0, top), Vector2(size.x - 30.0, size.y),
			Vector2(30.0, size.y),
		]), Tone.NIGHT_2)
	ink.box(Rect2(0.0, top, size.x, 2.5), K0)
	var foot: Rect2 = Rect2(middle - 170.0, top - 2.0, 340.0, 14.0)
	ink.box(foot, _c(CASE_LOW))
	ink.frame(foot, K0, 2.5)


func _mug(ink: Ink, at: Rect2) -> void:
	var cup: Rect2 = Rect2(at.position + Vector2(12.0, 4.0), Vector2(34.0, 44.0))
	ink.ring(cup.position + Vector2(52.0, 48.0), 19.0, K0, 1.5)
	ink.arc(cup.position + Vector2(28.0, 24.0), 10.0, PI * 0.5, PI * 1.5, K0, 6.0)
	ink.box(cup, _c(Tone.BONE))
	ink.frame(cup, K0, 2.5)
	ink.box(Rect2(cup.position + Vector2(4.0, 4.0), Vector2(26.0, 5.0)), _c(COFFEE))


## The quiet keyboard: flat keys in a light case.
func _keyboard(ink: Ink, at: Rect2) -> void:
	var middle: float = at.get_center().x
	var top: float = at.position.y
	var board: PackedVector2Array = PackedVector2Array([
		Vector2(middle - 248.0, top + 28.0), Vector2(middle + 248.0, top + 28.0),
		Vector2(middle + 270.0, top + 88.0), Vector2(middle - 270.0, top + 88.0),
	])
	ink.fill(board, _c(CASE))
	ink.edge(board, K0, 2.5)
	for row: int in 3:
		var y: float = top + 36.0 + float(row) * 17.0
		var x: float = middle - 236.0 - float(row) * 5.0
		var end: float = middle + 236.0 + float(row) * 5.0
		var index: int = 0
		while x < end - 18.0:
			var wide: float = 24.0 if (index + row) % 9 != 4 else 50.0
			wide = minf(wide, end - x)
			ink.box(Rect2(x, y, wide - 3.0, 13.0), _c(Metal.KEY))
			ink.box(Rect2(x, y + 13.0, wide - 3.0, 2.0), _c(Metal.KEY_SIDE))
			x += wide
			index += 1


## The loud keyboard: a dark case, high keys with a gap between them, and a coiled cable.
func _loud_keyboard(ink: Ink, at: Rect2) -> void:
	var middle: float = at.get_center().x
	var top: float = at.position.y
	# The cable makes turns on its way to the computer.
	var cable: PackedVector2Array = PackedVector2Array()
	for turn: int in 11:
		cable.append(Vector2(middle - 262.0 + float(turn) * 7.0, top + (6.0 if turn % 2 == 0 else 16.0)))
	cable.append(Vector2(middle - 186.0, top + 21.0))
	ink.edge(cable, K0, 2.0, false)
	var board: PackedVector2Array = PackedVector2Array([
		Vector2(middle - 250.0, top + 20.0), Vector2(middle + 250.0, top + 20.0),
		Vector2(middle + 276.0, top + 88.0), Vector2(middle - 276.0, top + 88.0),
	])
	ink.fill(board, _c(Tone.GRAPHITE))
	ink.edge(board, K0, 2.5)
	for row: int in 3:
		var y: float = top + 28.0 + float(row) * 20.0
		var x: float = middle - 238.0 - float(row) * 6.0
		var end: float = middle + 238.0 + float(row) * 6.0
		var index: int = 0
		while x < end - 20.0:
			var wide: float = 28.0 if (index + row * 2) % 8 != 5 else 58.0
			wide = minf(wide, end - x)
			var is_yellow: bool = (row == 0 and index == 0) or (row == 1 and x + wide > end - 30.0)
			var key: Rect2 = Rect2(x, y, wide - 6.0, 11.0)
			ink.box(Rect2(key.position.x, key.end.y, key.size.x, 6.0), _c(Tone.STEEL_LOW))
			ink.box(key, _c(Tone.SPOT if is_yellow else Tone.BONE))
			x += wide
			index += 1


func _mouse(ink: Ink, at: Rect2) -> void:
	var left: float = at.position.x
	var top: float = at.position.y
	ink.edge(PackedVector2Array([
		Vector2(left + 32.0, top + 48.0), Vector2(left + 38.0, top + 26.0), Vector2(left + 22.0, top + 12.0),
		Vector2(left + 4.0, top + 4.0),
	]), K0, 2.0, false)
	var body: PackedVector2Array = PackedVector2Array([
		Vector2(left + 14.0, top + 48.0), Vector2(left + 52.0, top + 48.0), Vector2(left + 58.0, top + 88.0),
		Vector2(left + 8.0, top + 88.0),
	])
	ink.fill(body, _c(CASE))
	ink.edge(body, K0, 2.5)
	ink.line(Vector2(left + 33.0, top + 48.0), Vector2(left + 33.0, top + 68.0), K0, 1.2)


## A plant of plastic in a light pot. Its leaves stand in front of the frame of the monitor.
func _plant(ink: Ink, at: Rect2) -> void:
	var o: Vector2 = at.position
	var leaves: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(66.0, 72.0), Vector2(4.0, 52.0), Vector2(38.0, 54.0)]),
		PackedVector2Array([Vector2(70.0, 72.0), Vector2(132.0, 56.0), Vector2(100.0, 56.0)]),
		PackedVector2Array([Vector2(66.0, 72.0), Vector2(24.0, 12.0), Vector2(54.0, 42.0)]),
		PackedVector2Array([Vector2(72.0, 72.0), Vector2(122.0, 20.0), Vector2(98.0, 56.0)]),
		PackedVector2Array([Vector2(64.0, 72.0), Vector2(72.0, 2.0), Vector2(84.0, 42.0)]),
	]
	for leaf: PackedVector2Array in leaves:
		var shape: PackedVector2Array = PackedVector2Array([o + leaf[0], o + leaf[1], o + leaf[2]])
		ink.fill(shape, _c(LEAF))
		# A line of less than 2 has no square on the point of the leaf.
		ink.edge(shape, K0, 1.8)
		# The middle line of the leaf.
		ink.line(shape[0], shape[1].lerp(shape[2], 0.35), _c(LEAF_LOW), 1.5)
	var pot: PackedVector2Array = PackedVector2Array([
		o + Vector2(40.0, 76.0), o + Vector2(98.0, 76.0), o + Vector2(90.0, 124.0), o + Vector2(48.0, 124.0),
	])
	ink.fill(pot, _c(Tone.BONE))
	ink.edge(pot, K0, 2.5)
	var rim: Rect2 = Rect2(o + Vector2(34.0, 68.0), Vector2(70.0, 10.0))
	ink.box(rim, _c(Tone.BONE))
	ink.frame(rim, K0, 2.5)


## A coffee machine for one type of coffee. Its lamp is on while the room has power.
func _coffee(ink: Ink, at: Rect2) -> void:
	var o: Vector2 = at.position
	var body: Color = _c(Tone.BLUE)
	# The jug stands in the machine.
	var jug: Rect2 = Rect2(o + Vector2(40.0, 44.0), Vector2(36.0, 42.0))
	ink.arc(jug.position + Vector2(36.0, 20.0), 8.0, -PI * 0.5, PI * 0.5, K0, 4.0)
	ink.box(jug, _c(Tone.BONE))
	ink.box(Rect2(jug.position.x, jug.position.y + 18.0, jug.size.x, 24.0), _c(COFFEE))
	ink.frame(jug, K0, 2.5)
	ink.box(Rect2(o + Vector2(54.0, 34.0), Vector2(8.0, 6.0)), K0)
	for part: Rect2 in [Rect2(2.0, 2.0, 84.0, 32.0), Rect2(2.0, 2.0, 34.0, 100.0), Rect2(2.0, 86.0, 84.0, 16.0)]:
		ink.box(Rect2(o + part.position, part.size).grow(2.0), K0)
	for part: Rect2 in [Rect2(2.0, 2.0, 84.0, 32.0), Rect2(2.0, 2.0, 34.0, 100.0), Rect2(2.0, 86.0, 84.0, 16.0)]:
		ink.box(Rect2(o + part.position, part.size), body)
	ink.box(Rect2(o + Vector2(2.0, 28.0), Vector2(84.0, 6.0)), _c(Tone.BLUE_HIGH))
	var lamp: Rect2 = Rect2(o + Vector2(10.0, 12.0), Vector2(9.0, 7.0))
	ink.box(lamp.grow(1.2), K0)
	ink.box(lamp, Tone.UNLIT if is_dark else Tone.SPOT)
	ink.text(ArtFonts.head(), o + Vector2(28.0, 22.0), "BREW", 14, _c(Tone.BONE))


## A second monitor that does not match the first one. It is partly out of the picture, and
## it shows a small copy of a window.
func _second_monitor(ink: Ink, at: Rect2) -> void:
	var o: Vector2 = at.position
	var body: Color = _c(Tone.GRAPHITE_HIGH)
	var foot: Rect2 = Rect2(o + Vector2(60.0, 108.0), Vector2(84.0, 10.0))
	ink.box(foot, body)
	ink.frame(foot, K0, 2.5)
	var neck: Rect2 = Rect2(o + Vector2(90.0, 92.0), Vector2(24.0, 18.0))
	ink.box(neck, body)
	ink.frame(neck, K0, 2.5)
	var box: PackedVector2Array = PackedVector2Array([
		o + Vector2(4.0, 8.0), o + Vector2(194.0, 2.0), o + Vector2(194.0, 98.0), o + Vector2(4.0, 92.0),
	])
	ink.fill(box, body)
	ink.edge(box, K0, 2.5)
	var glass: PackedVector2Array = PackedVector2Array([
		o + Vector2(14.0, 17.0), o + Vector2(190.0, 11.0), o + Vector2(190.0, 88.0), o + Vector2(14.0, 83.0),
	])
	ink.fill(glass, Shutters.GLASS_OFF if is_dark else scheme.wall)
	ink.edge(glass, K0, 1.5)
	var lamp: Rect2 = Rect2(o + Vector2(10.0, 86.0), Vector2(5.0, 3.0))
	ink.box(lamp, Tone.UNLIT if is_dark else Tone.SPOT)
	if is_dark:
		return
	# The small window: a title, some lines of text, and one button.
	var window: Rect2 = Rect2(o + Vector2(30.0, 26.0), Vector2(100.0, 48.0))
	ink.box(window.grow(1.0), scheme.dark)
	ink.box(window, scheme.face)
	ink.box(Rect2(window.position + Vector2(2.0, 2.0), Vector2(window.size.x - 4.0, 9.0)), scheme.title)
	for row: int in 3:
		ink.box(Rect2(window.position + Vector2(8.0, 17.0 + float(row) * 8.0), Vector2(52.0 - float(row) * 10.0, 3.0)),
				scheme.text)
	var button: Rect2 = Rect2(window.end - Vector2(30.0, 13.0), Vector2(24.0, 9.0))
	ink.box(button.grow(1.0), scheme.dark)
	ink.box(button, scheme.face_high)
	# The task bar of the system.
	ink.box(Rect2(o + Vector2(14.0, 78.0), Vector2(176.0, 6.0)), scheme.face)
