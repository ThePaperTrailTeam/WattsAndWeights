class_name RackBack
extends Control
## The wall and the frame of the rack, behind the machines. A machine at work puts light on
## the wall. It draws again only after a change of this light.

const POST: float = 14.0

## True for each place with a machine at work.
var lit: Array[bool] = []:
	set(value):
		if value != lit:
			lit = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	paint(Ink.new(self))


func paint(ink: Ink) -> void:
	var origin: Vector2 = RackScene.origin(size)
	var left: float = 20.0
	var right: float = size.x - 34.0
	var top: float = origin.y + 66.0
	var low: float = origin.y + RackScene.SHELVES[1]
	ink.box(Rect2(Vector2.ZERO, size), Tone.NIGHT_1)
	_bricks(ink, Rect2(origin + Vector2(900.0, 82.0), Vector2(300.0, 78.0)), 4)
	_bricks(ink, Rect2(origin + Vector2(330.0, 392.0), Vector2(240.0, 91.0)), 9)
	for index: int in lit.size():
		if not lit[index]:
			continue
		var room: Rect2 = RackScene.place_rect(index, size)
		var floor_y: float = room.position.y + RackPlace.MACHINE_HIGH
		ink.fill(PackedVector2Array([
			Vector2(room.position.x + 34.0, floor_y), room.position + Vector2(2.0, -4.0),
			room.position + Vector2(250.0, -4.0), Vector2(room.position.x + 218.0, floor_y),
		]), Tone.NIGHT_2)
	ink.line(Vector2(left + POST, top), Vector2(right, low), Tone.NIGHT_0, 2.0)
	ink.line(Vector2(right, top), Vector2(left + POST, low), Tone.NIGHT_0, 2.0)
	for post: float in [left, right]:
		ink.box(Rect2(post, 0.0, POST, size.y), Tone.NIGHT_0)
		var hole: float = 70.0
		while hole < size.y:
			ink.box(Rect2(post + 5.5, hole, 3.0, 6.0), Tone.NIGHT_1)
			hole += 22.0
	for shelf: float in RackScene.SHELVES:
		var y: float = origin.y + shelf
		ink.box(Rect2(left, y, right + POST - left, 12.0), Tone.NIGHT_0)
		ink.box(Rect2(left, y + 1.0, right + POST - left, 1.0), Tone.NIGHT_2)
		# The power strip of the shelf, on the wall.
		ink.box(Rect2(left + 40.0, y - 220.0, right - left - 66.0, 4.0), Tone.NIGHT_0)


## Some bricks that show through the paint. The rows do not end at one line.
func _bricks(ink: Ink, area: Rect2, seed: int) -> void:
	var brick: Vector2 = Vector2(60.0, 26.0)
	for row: int in int(area.size.y / brick.y):
		var y: float = area.position.y + float(row) * brick.y
		var start: float = area.position.x + float((seed + row * 5) % 3) * brick.x / 2.0
		var end: float = area.end.x - float((seed * 3 + row * 7) % 3) * brick.x / 2.0
		ink.line(Vector2(start, y), Vector2(end, y), Tone.NIGHT_0)
		ink.line(Vector2(start, y + brick.y), Vector2(end, y + brick.y), Tone.NIGHT_0)
		var x: float = area.position.x + (brick.x / 2.0 if row % 2 == 1 else 0.0)
		while x <= end:
			if x >= start:
				ink.line(Vector2(x, y), Vector2(x, y + brick.y), Tone.NIGHT_0)
			x += brick.x
