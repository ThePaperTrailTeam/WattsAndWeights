class_name DeskArt
extends Control
## The picture of the work computer: the monitor on the desk, the wallpaper, and the bar of
## the tasks. It has no control. `screen_rect` tells where the screen is.

const K0: Color = Tone.NIGHT_0
const CASE: Color = Color("cfc8b2")
const CASE_LOW: Color = Color("a59e88")
const COFFEE: Color = Color("5a3b22")
const TASK_BAR: float = 30.0
## The height of the desk and of the frame of the monitor below the screen.
const BELOW: float = 128.0
const DESK: float = 86.0

## True while the computer has no power.
var is_dark: bool = false:
	set(value):
		if value != is_dark:
			is_dark = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## The glass of the monitor in a window of this size.
static func screen_rect(room: Vector2) -> Rect2:
	return Rect2(StatusSkin.SCREEN_X, StatusSkin.SCREEN_Y, room.x - StatusSkin.SCREEN_X * 2.0,
			room.y - StatusSkin.SCREEN_Y - BELOW)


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
	else:
		_wall(ink, screen)
	ink.frame(screen.grow(1.0), K0, 2.5)
	_desk(ink)


func _monitor(ink: Ink) -> void:
	var box: Rect2 = Rect2(10.0, -10.0, size.x - 20.0, size.y - DESK + 10.0)
	ink.box(box, CASE)
	ink.box(Rect2(box.position.x, box.end.y - 8.0, box.size.x, 8.0), CASE_LOW)
	ink.frame(box, K0, 2.5)
	var y: float = size.y - 120.0
	var sticker: Rect2 = Rect2(60.0, y, 144.0, 22.0)
	ink.box(sticker, Metal.PLATE)
	ink.frame(sticker, K0, 1.0)
	Shutters.mark(ink, sticker.position + Vector2(5.0, 3.0), 16.0)
	ink.text(ArtFonts.head(), sticker.position + Vector2(24.0, 16.0), "MADE FOR SHUTTERS 99", 11, K0)
	for key: int in 4:
		var knob: Rect2 = Rect2(size.x - 260.0 + float(key) * 26.0, y + 6.0, 18.0, 9.0)
		ink.box(knob, CASE_LOW)
		ink.frame(knob, K0, 1.0)
	var power: Rect2 = Rect2(size.x - 120.0, y + 2.0, 30.0, 16.0)
	ink.box(power, CASE_LOW)
	ink.frame(power, K0, 1.2)
	var light: Rect2 = Rect2(size.x - 78.0, y + 7.0, 8.0, 6.0)
	ink.box(light, Tone.UNLIT if is_dark else Tone.SPOT)
	ink.frame(light, K0, 1.0)


## The wallpaper: a closed shutter. One slat hangs.
func _wall(ink: Ink, screen: Rect2) -> void:
	ink.box(screen, Shutters.WALL)
	var y: float = screen.position.y + 36.0
	var row: int = 0
	while y < screen.end.y - TASK_BAR - 27.0:
		if row == 9:
			ink.fill(PackedVector2Array([
				Vector2(screen.position.x, y + 21.0), Vector2(screen.end.x, y + 37.0),
				Vector2(screen.end.x, y + 43.0), Vector2(screen.position.x, y + 27.0),
			]), Shutters.WALL_LOW)
		else:
			ink.box(Rect2(screen.position.x, y + 21.0, screen.size.x, 6.0), Shutters.WALL_LOW)
		y += 27.0
		row += 1
	var at: Vector2 = Vector2(screen.position.x + 216.0, screen.end.y - 84.0)
	Shutters.mark(ink, at, 44.0)
	ink.text(ArtFonts.head_tight(), at + Vector2(44.0, 35.0), Shutters.NAME, 36, Shutters.LIGHT)
	ink.text(ArtFonts.sans_medium(), at + Vector2(208.0, 22.0), "Most of the slats", 13,
			Shutters.LIGHT)
	ink.text(ArtFonts.sans_medium(), at + Vector2(208.0, 37.0), "are there.", 13, Shutters.LIGHT)
	Shutters.raised(ink, Rect2(screen.position.x, screen.end.y - TASK_BAR, screen.size.x, TASK_BAR))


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
	ink.box(foot, CASE_LOW)
	ink.frame(foot, K0, 2.5)
	_keyboard(ink, Vector2(middle, top))
	var cup: Vector2 = Vector2(middle - 376.0, top + 18.0)
	ink.ring(cup + Vector2(52.0, 48.0), 19.0, K0, 1.5)
	ink.arc(cup + Vector2(28.0, 24.0), 10.0, PI * 0.5, PI * 1.5, K0, 6.0)
	ink.box(Rect2(cup, Vector2(34.0, 44.0)), Tone.BONE)
	ink.frame(Rect2(cup, Vector2(34.0, 44.0)), K0, 2.5)
	ink.box(Rect2(cup + Vector2(4.0, 4.0), Vector2(26.0, 5.0)), COFFEE)


## The keyboard and the mouse. `at` is the middle of the back side of the desk.
func _keyboard(ink: Ink, at: Vector2) -> void:
	var board: PackedVector2Array = PackedVector2Array([
		at + Vector2(-248.0, 30.0), at + Vector2(248.0, 30.0), at + Vector2(270.0, 90.0),
		at + Vector2(-270.0, 90.0),
	])
	ink.fill(board, CASE)
	ink.edge(board, K0, 2.5)
	for row: int in 3:
		var y: float = at.y + 38.0 + float(row) * 17.0
		var x: float = at.x - 236.0 - float(row) * 5.0
		var end: float = at.x + 236.0 + float(row) * 5.0
		var index: int = 0
		while x < end - 18.0:
			var wide: float = 24.0 if (index + row) % 9 != 4 else 50.0
			wide = minf(wide, end - x)
			ink.box(Rect2(x, y, wide - 3.0, 13.0), Metal.KEY)
			ink.box(Rect2(x, y + 13.0, wide - 3.0, 2.0), Metal.KEY_SIDE)
			x += wide
			index += 1
	ink.edge(PackedVector2Array([
		at + Vector2(322.0, 50.0), at + Vector2(328.0, 26.0), at + Vector2(300.0, 12.0),
		at + Vector2(260.0, 6.0),
	]), K0, 2.0, false)
	var mouse: PackedVector2Array = PackedVector2Array([
		at + Vector2(304.0, 50.0), at + Vector2(342.0, 50.0), at + Vector2(348.0, 90.0),
		at + Vector2(298.0, 90.0),
	])
	ink.fill(mouse, CASE)
	ink.edge(mouse, K0, 2.5)
	ink.line(at + Vector2(323.0, 50.0), at + Vector2(323.0, 70.0), K0, 1.2)
