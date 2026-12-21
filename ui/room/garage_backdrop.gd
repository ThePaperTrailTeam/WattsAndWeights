class_name GarageBackdrop
extends Control
## The garage with no machine in it: the wall, the floor, the workbench, the shelves, the
## door, and the small things. It shows all colors in full light. `RoomLight` makes it dark.
## It draws one time, and again only after a change of its size or of the breaker.

const BRICK: Vector2 = Vector2(38.0, 15.0)
const BRICK_GAP: float = 2.0

## The main switch of the breaker panel points up when the power is on.
var breaker_on: bool = true:
	set(value):
		if breaker_on != value:
			breaker_on = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var pen: PartPen = PartPen.new(self, RoomPlan.origin(size), 1.0)
	_wall(pen)
	_floor(pen)
	_pipes(pen)
	_extra_wall(pen)
	_breaker(pen)
	_pegboard(pen)
	_door(pen)
	_rack(pen)
	_bench(pen)
	_lamp(pen)
	_boxes(pen)
	_mower(pen)
	_stool(pen)


func _wall(pen: PartPen) -> void:
	var left: float = -pen.origin.x
	var top: float = -pen.origin.y
	var wide: float = size.x
	pen.box(Rect2(left, top, wide, RoomPlan.BASE_Y - top), 0.0, Palette.MORTAR)
	var pitch: Vector2 = BRICK + Vector2(BRICK_GAP, BRICK_GAP)
	var first_row: int = floori(top / pitch.y) - 1
	var last_row: int = floori(RoomPlan.BASE_Y / pitch.y)
	var first: int = floori(left / pitch.x) - 1
	var last: int = ceili((left + wide) / pitch.x) + 1
	for row: int in range(first_row, last_row + 1):
		var shift: float = pitch.x / 2.0 if posmod(row, 2) == 1 else 0.0
		for column: int in range(first, last + 1):
			var luck: float = RoomPlan.chance(row, column)
			var color: Color = Palette.BRICK.lerp(Palette.BRICK_HIGH, luck)
			if luck > 0.86:
				color = Palette.BRICK_LOW
			elif luck < 0.06:
				color = Palette.BRICK_LOW.lerp(Palette.MORTAR, 0.4)
			var at: Vector2 = Vector2(float(column) * pitch.x + shift, float(row) * pitch.y)
			var brick: Rect2 = Rect2(at, BRICK)
			if brick.end.y > RoomPlan.BASE_Y:
				brick.size.y = RoomPlan.BASE_Y - at.y
			if brick.size.y > 1.0:
				draw_rect(Rect2(pen.px(brick.position), brick.size), color)
	# The base of the wall.
	var base: Rect2 = Rect2(left, RoomPlan.BASE_Y, wide, RoomPlan.FLOOR_Y - RoomPlan.BASE_Y)
	pen.box(base, 0.0, Palette.CONCRETE, Palette.CONCRETE_LOW)
	pen.line(base.position, Vector2(base.end.x, base.position.y), Palette.PAPER_LOW, 1.5)


func _floor(pen: PartPen) -> void:
	var left: float = -pen.origin.x
	var wide: float = size.x
	var floor_rect: Rect2 = Rect2(
			left, RoomPlan.FLOOR_Y, wide, RoomPlan.BLOCK.y - RoomPlan.FLOOR_Y)
	pen.box(floor_rect, 0.0, Palette.CONCRETE_LOW, Palette.CONCRETE)
	pen.line(
			floor_rect.position, Vector2(floor_rect.end.x, floor_rect.position.y),
			Palette.CONCRETE_LINE, 2.0)
	# The joints of the concrete. They open to the front, so the floor has depth.
	var joint: Color = Palette.fade(Palette.CONCRETE_LINE, 0.55)
	var middle: float = RoomPlan.BLOCK.x / 2.0
	var x: float = floorf(left / 214.0) * 214.0
	while x < left + wide + 214.0:
		pen.line(
				Vector2(x, RoomPlan.FLOOR_Y), Vector2(x + (x - middle) * 0.22, RoomPlan.BLOCK.y),
				joint, 1.5)
		x += 214.0
	pen.line(Vector2(left, 600.0), Vector2(left + wide, 600.0), joint, 1.5)
	# The shadows where the large things stand.
	var shadow: Color = Palette.fade(Palette.SHADOW, 0.28)
	for thing: Rect2 in [RoomPlan.BENCH, RoomPlan.RACK]:
		pen.box(Rect2(thing.position.x - 4.0, RoomPlan.FLOOR_Y, thing.size.x + 8.0, 9.0), 4.0, shadow)
	_oval(pen, Vector2(1158.0, 594.0), Vector2(74.0, 9.0), shadow)
	_oval(pen, Vector2(960.0, 568.0), Vector2(52.0, 7.0), shadow)
	# An old oil mark below the lawnmower.
	_oval(pen, Vector2(1128.0, 612.0), Vector2(30.0, 7.0), Palette.fade(Palette.RUBBER, 0.22))


## A flat oval, for a shadow or a mark on the floor.
func _oval(pen: PartPen, center: Vector2, radius: Vector2, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for step: int in 24:
		var at: float = TAU * float(step) / 24.0
		points.append(center + Vector2(cos(at) * radius.x, sin(at) * radius.y))
	pen.shape(points, color)


## The pipes that carry the cables from the breaker panel to the lamp and to the shelves.
func _pipes(pen: PartPen) -> void:
	var top: float = minf(64.0, -pen.origin.y + 64.0)
	var panel: float = RoomPlan.BREAKER.get_center().x
	var route: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(panel, RoomPlan.BREAKER.position.y), Vector2(panel, top)]),
		PackedVector2Array([Vector2(panel, top), Vector2(RoomPlan.RACK.position.x + 5.0, top)]),
		PackedVector2Array([
			Vector2(RoomPlan.RACK.position.x + 5.0, top),
			Vector2(RoomPlan.RACK.position.x + 5.0, RoomPlan.RACK.position.y),
		]),
	]
	for pipe: PackedVector2Array in route:
		pen.path(pipe, Palette.ALU_LOW, 5.0)
		pen.path(pipe, Palette.ALU, 2.0)
	var x: float = panel + 60.0
	while x < RoomPlan.RACK.position.x:
		pen.box(Rect2(x, top - 4.5, 5.0, 9.0), 1.0, Palette.STEEL_EDGE)
		x += 96.0
	pen.box(Rect2(RoomPlan.LAMP.x - 8.0, top - 8.0, 16.0, 16.0), 2.0, Palette.ALU, Palette.ALU_LOW)


## The things on the wall that only a wide window shows.
func _extra_wall(pen: PartPen) -> void:
	# A ladder at the left.
	for rail: float in [-150.0, -112.0]:
		pen.line(
				Vector2(rail, RoomPlan.FLOOR_Y), Vector2(rail + 46.0, 150.0), Palette.WOOD_LOW, 7.0)
		pen.line(Vector2(rail, RoomPlan.FLOOR_Y), Vector2(rail + 46.0, 150.0), Palette.WOOD, 4.0)
	for step: int in 9:
		var share: float = (float(step) + 0.7) / 10.0
		var y: float = lerpf(RoomPlan.FLOOR_Y, 150.0, share)
		pen.line(
				Vector2(-150.0 + 46.0 * share, y), Vector2(-112.0 + 46.0 * share, y),
				Palette.WOOD_HIGH, 4.0)
	# A shelf with cans and a hose at the right.
	pen.box(Rect2(1310.0, 300.0, 124.0, 7.0), 1.0, Palette.WOOD_HIGH, Palette.WOOD_LOW)
	var cans: Array[Color] = [Palette.TRIMS[4], Palette.PAPER, Palette.TRIMS[1], Palette.TRIMS[2]]
	for index: int in cans.size():
		var can: Rect2 = Rect2(
				1318.0 + float(index) * 28.0, 272.0 + float(index % 2) * 6.0, 22.0,
				28.0 - float(index % 2) * 6.0)
		pen.box(can, 2.0, cans[index], cans[index].darkened(0.3))
		pen.box(Rect2(can.position.x, can.position.y, can.size.x, 3.0), 1.0, Palette.ALU_HIGH)
	for ring: int in 4:
		pen.ring(Vector2(1372.0, 410.0), 38.0 - float(ring) * 6.0, Palette.MOWER_LOW, 5.0)
		pen.ring(Vector2(1372.0, 410.0), 38.0 - float(ring) * 6.0, Palette.MOWER, 2.0)
	pen.box(Rect2(1364.0, 364.0, 16.0, 12.0), 2.0, Palette.STEEL_EDGE, Palette.STEEL)


func _breaker(pen: PartPen) -> void:
	var box: Rect2 = RoomPlan.BREAKER
	pen.box(box, 3.0, Palette.ALU, Palette.ALU_LOW)
	pen.frame(box, 3.0, Palette.STEEL)
	var door: Rect2 = box.grow_individual(-5.0, -18.0, -5.0, -6.0)
	pen.box(door, 2.0, Palette.ALU_HIGH, Palette.ALU)
	pen.frame(door, 2.0, Palette.ALU_LOW)
	# A row of small switches, and the main switch above them.
	for index: int in 4:
		pen.box(
				Rect2(door.position.x + 4.0 + float(index) * 7.0, door.end.y - 20.0, 5.0, 12.0),
				1.0, Palette.STEEL_DARK)
		var up: float = 0.0 if breaker_on else 6.0
		pen.box(
				Rect2(door.position.x + 4.5 + float(index) * 7.0, door.end.y - 19.0 + up, 4.0, 5.0),
				1.0, Palette.PAPER)
	var main: Rect2 = Rect2(door.position.x + 7.0, door.position.y + 5.0, 20.0, 18.0)
	pen.box(main, 2.0, Palette.STEEL_DARK)
	var lever: Rect2 = Rect2(
			main.position.x + 6.0, main.position.y + (2.0 if breaker_on else 9.0), 8.0, 7.0)
	pen.box(lever, 1.5, Palette.GOOD if breaker_on else Palette.BAD)
	# The sign that says that this box holds power.
	var sign_at: Vector2 = Vector2(box.position.x + 12.0, box.position.y + 10.0)
	pen.shape(PackedVector2Array([
		sign_at + Vector2(0.0, -6.0), sign_at + Vector2(6.5, 5.0), sign_at + Vector2(-6.5, 5.0),
	]), Palette.WARN)
	pen.line(sign_at + Vector2(0.0, -2.0), sign_at + Vector2(0.0, 2.0), Palette.INK, 1.4)
	# The socket of the small light. `RoomLight` draws the light.
	pen.disc(RoomPlan.BREAKER_LIGHT, 3.2, Palette.STEEL_DARK)


func _pegboard(pen: PartPen) -> void:
	var board: Rect2 = RoomPlan.PEGBOARD
	pen.box(board, 2.0, Palette.BOARD_WALL, Palette.WOOD)
	pen.dots(board.grow(-5.0), 10.0, 0.9, Palette.fade(Palette.WOOD_LOW, 0.8))
	pen.frame(board, 2.0, Palette.WOOD_LOW, 2.0)
	var x: float = board.position.x
	var y: float = board.position.y
	# A hammer.
	pen.box(Rect2(x + 20.0, y + 22.0, 5.0, 62.0), 2.0, Palette.WOOD_HIGH, Palette.WOOD)
	pen.box(Rect2(x + 10.0, y + 14.0, 26.0, 11.0), 2.0, Palette.ALU, Palette.ALU_LOW)
	# A wrench.
	pen.box(Rect2(x + 47.0, y + 24.0, 6.0, 54.0), 2.0, Palette.ALU_HIGH, Palette.ALU)
	pen.ring(Vector2(x + 50.0, y + 19.0), 6.0, Palette.ALU, 4.0)
	pen.ring(Vector2(x + 50.0, y + 83.0), 4.5, Palette.ALU, 3.5)
	# Pliers.
	var joint: Vector2 = Vector2(x + 72.0, y + 44.0)
	for grip: Vector2 in [Vector2(74.0, 66.0), Vector2(70.0, 80.0)]:
		var arm: PackedVector2Array = PackedVector2Array([
			Vector2(x + grip.x, y + 16.0), joint, Vector2(x + grip.y, y + 84.0),
		])
		pen.path(arm, Palette.TRIMS[4], 5.0)
	pen.path(
			PackedVector2Array([Vector2(x + 74.0, y + 14.0), Vector2(x + 72.5, y + 40.0)]),
			Palette.ALU, 4.0)
	pen.path(
			PackedVector2Array([Vector2(x + 70.0, y + 14.0), Vector2(x + 71.5, y + 40.0)]),
			Palette.ALU, 4.0)
	pen.disc(Vector2(x + 72.0, y + 42.0), 2.6, Palette.STEEL)
	# The place of the screwdriver. Garage 2 still has the screwdriver.
	var chalk: Color = Palette.fade(Palette.PAPER, 0.8)
	_dashes(pen, Rect2(x + 94.0, y + 14.0, 12.0, 28.0), chalk)
	_dashes(pen, Rect2(x + 98.0, y + 42.0, 4.0, 40.0), chalk)
	var note: Rect2 = Rect2(x + 88.0, y + 88.0, 26.0, 17.0)
	pen.box(note, 1.0, Palette.PAPER, Palette.PAPER_LOW)
	pen.disc(Vector2(note.get_center().x, note.position.y + 2.5), 1.6, Palette.TRIMS[5])
	if pen.zoom >= 1.5:
		pen.text(note.get_center() + Vector2(0.0, 1.5), "IOU", 4.2, Palette.INK)
	else:
		pen.line(
				note.position + Vector2(5.0, 8.0), note.position + Vector2(21.0, 8.0), Palette.INK)
		pen.line(
				note.position + Vector2(5.0, 12.0), note.position + Vector2(16.0, 12.0),
				Palette.INK)


## The outline of a box as short lines, as a person draws it with chalk.
func _dashes(pen: PartPen, box: Rect2, color: Color) -> void:
	var corners: Array[Vector2] = [
		box.position, Vector2(box.end.x, box.position.y), box.end,
		Vector2(box.position.x, box.end.y), box.position,
	]
	for side: int in 4:
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[side + 1]
		var count: int = maxi(1, roundi(from.distance_to(to) / 7.0))
		for index: int in count:
			var start: float = float(index) / float(count)
			var end: float = (float(index) + 0.55) / float(count)
			pen.line(from.lerp(to, start), from.lerp(to, end), color, 1.4)


## The large door for the car that is not here.
func _door(pen: PartPen) -> void:
	var door: Rect2 = RoomPlan.DOOR
	pen.box(door.grow_individual(8.0, 22.0, 8.0, 0.0), 2.0, Palette.STEEL_HIGH, Palette.STEEL)
	pen.box(
			Rect2(door.position.x - 4.0, door.position.y - 18.0, door.size.x + 8.0, 16.0), 3.0,
			Palette.STEEL_EDGE, Palette.STEEL_HIGH)
	var slat: float = 20.3
	var y: float = door.position.y
	while y < door.end.y - 1.0:
		var high: float = minf(slat, door.end.y - y)
		pen.box(
				Rect2(door.position.x, y, door.size.x, high - 1.5), 0.0, Palette.DOOR,
				Palette.DOOR_LOW)
		y += slat
	for rail: float in [door.position.x, door.end.x - 5.0]:
		pen.box(
				Rect2(rail, door.position.y, 5.0, door.size.y), 0.0, Palette.STEEL_HIGH,
				Palette.STEEL)
	var handle: Vector2 = Vector2(door.get_center().x, door.end.y - 34.0)
	pen.box(Rect2(handle.x - 22.0, handle.y, 44.0, 6.0), 3.0, Palette.STEEL_EDGE, Palette.STEEL)
	pen.box(
			Rect2(handle.x - 5.0, handle.y - 22.0, 10.0, 12.0), 2.0, Palette.STEEL,
			Palette.STEEL_DARK)
	# The switch of the light, and a broom.
	pen.box(Rect2(880.0, 322.0, 14.0, 20.0), 2.0, Palette.PAPER, Palette.PAPER_LOW)
	pen.box(Rect2(884.5, 327.0, 5.0, 9.0), 1.0, Palette.ALU_LOW)
	pen.line(Vector2(868.0, 300.0), Vector2(878.0, 536.0), Palette.WOOD_LOW, 4.0)
	pen.line(Vector2(868.0, 300.0), Vector2(878.0, 536.0), Palette.WOOD_HIGH, 1.5)
	pen.shape(PackedVector2Array([
		Vector2(864.0, 532.0), Vector2(892.0, 530.0), Vector2(897.0, 554.0), Vector2(862.0, 554.0),
	]), Palette.CARTON_LOW)
	pen.columns(Rect2(865.0, 538.0, 30.0, 16.0), 4.0, Palette.WOOD_LOW, 1.0)


## The shelves for eight machines.
func _rack(pen: PartPen) -> void:
	var rack: Rect2 = RoomPlan.RACK
	var brace: Color = Palette.fade(Palette.STEEL, 0.9)
	pen.line(
			rack.position + Vector2(8.0, 8.0), Vector2(rack.end.x - 8.0, rack.end.y - 30.0), brace,
			3.0)
	pen.line(
			Vector2(rack.end.x - 8.0, rack.position.y + 8.0),
			Vector2(rack.position.x + 8.0, rack.end.y - 30.0), brace, 3.0)
	# The power strips on the wall. The cable of each machine goes to one of them.
	for shelf: float in RoomPlan.SHELVES:
		var strip: Rect2 = Rect2(rack.position.x + 14.0, shelf - 20.0, rack.size.x - 28.0, 7.0)
		pen.box(strip, 2.0, Palette.PAPER, Palette.PAPER_LOW)
		pen.columns(strip.grow_individual(-6.0, -2.0, -6.0, -2.0), 14.0, Palette.STEEL, 2.0)
	for x: float in [rack.position.x, rack.end.x - RoomPlan.POST]:
		var post: Rect2 = Rect2(x, rack.position.y, RoomPlan.POST, rack.size.y)
		pen.box(post, 1.0, Palette.STEEL_EDGE, Palette.STEEL_HIGH)
		pen.dots(post.grow_individual(-2.0, -6.0, -2.0, -6.0), 12.0, 1.4, Palette.STEEL_DARK)
	var boards: Array[float] = [rack.position.y]
	boards.append_array(RoomPlan.SHELVES)
	for index: int in boards.size():
		var board: Rect2 = Rect2(
				rack.position.x - 5.0, boards[index], rack.size.x + 10.0, RoomPlan.SHELF_THICK)
		pen.box(board, 1.0, Palette.WOOD_HIGH, Palette.WOOD)
		pen.box(
				Rect2(board.position.x, board.end.y - 3.0, board.size.x, 3.0), 1.0,
				Palette.STEEL_EDGE, Palette.STEEL_HIGH)
	# A small number for each place.
	for index: int in RoomPlan.place_count():
		var cell: Rect2 = RoomPlan.place(index)
		var label: Rect2 = Rect2(cell.position.x + 4.0, cell.end.y + 1.0, 11.0, 8.0)
		pen.box(label, 1.0, Palette.PAPER, Palette.PAPER_LOW)
		if pen.zoom >= 1.5:
			pen.text(label.get_center() + Vector2(0.0, 0.3), str(index + 1), 4.0, Palette.INK)
	# The things on the top board.
	var top: float = rack.position.y
	pen.box(
			Rect2(rack.end.x - 96.0, top - 34.0, 58.0, 34.0), 1.0, Palette.CARTON,
			Palette.CARTON_LOW)
	pen.box(Rect2(rack.end.x - 71.0, top - 34.0, 8.0, 34.0), 0.0, Palette.fade(Palette.PAPER, 0.7))
	pen.box(
			Rect2(rack.position.x + 22.0, top - 22.0, 40.0, 22.0), 2.0, Palette.TRIMS[4],
			Palette.TRIMS[4].darkened(0.35))
	pen.box(Rect2(rack.position.x + 36.0, top - 27.0, 12.0, 6.0), 2.0, Palette.STEEL_EDGE)
	for index: int in 3:
		var reel: Vector2 = Vector2(rack.position.x + 92.0 + float(index) * 20.0, top - 9.0)
		pen.ring(reel, 6.5, [Palette.TRIMS[1], Palette.TRIMS[3], Palette.PAPER][index], 5.0)


func _bench(pen: PartPen) -> void:
	var bench: Rect2 = RoomPlan.BENCH
	var top: float = RoomPlan.BENCH_TOP_Y
	var left: float = bench.position.x
	var right: float = bench.end.x
	# The legs, the back, and the low shelf.
	pen.box(
			Rect2(left + 8.0, top + 10.0, right - left - 16.0, 60.0), 0.0, Palette.WOOD_LOW,
			Palette.WOOD_LOW.darkened(0.25))
	for x: float in [left + 6.0, right - 18.0]:
		pen.box(
				Rect2(x, top + 10.0, 12.0, RoomPlan.FLOOR_Y - top - 10.0), 1.0, Palette.WOOD,
				Palette.WOOD_LOW)
	pen.box(
			Rect2(left + 10.0, 512.0, right - left - 20.0, 8.0), 1.0, Palette.WOOD_HIGH,
			Palette.WOOD)
	# Below: a tool box and two cartons.
	var tools: Rect2 = Rect2(left + 30.0, 482.0, 64.0, 30.0)
	pen.box(tools, 3.0, Palette.TRIMS[4], Palette.TRIMS[4].darkened(0.4))
	pen.box(
			Rect2(tools.position.x, tools.position.y + 8.0, tools.size.x, 2.0), 0.0,
			Palette.STEEL_DARK)
	pen.box(
			Rect2(tools.get_center().x - 12.0, tools.position.y - 6.0, 24.0, 7.0), 3.0,
			Palette.STEEL_EDGE, Palette.STEEL)
	pen.box(Rect2(tools.get_center().x - 4.0, tools.position.y + 11.0, 8.0, 6.0), 1.0, Palette.ALU)
	_carton(pen, Rect2(left + 112.0, 474.0, 56.0, 38.0))
	_carton(pen, Rect2(left + 176.0, 488.0, 44.0, 24.0))
	_carton(pen, Rect2(left + 40.0, 526.0, 70.0, 28.0))
	# The top.
	var slab: Rect2 = Rect2(left, top, right - left, 12.0)
	pen.box(slab, 2.0, Palette.WOOD_HIGH, Palette.WOOD)
	pen.line(Vector2(left, top + 9.0), Vector2(right, top + 9.0), Palette.WOOD_LOW, 1.5)
	# On the top: a mat, a cup, a jar of screws, and a small monitor with a keyboard.
	pen.box(Rect2(left + 16.0, top - 3.0, 96.0, 3.0), 1.0, Palette.TRIMS[4].darkened(0.2))
	pen.box(Rect2(left + 124.0, top - 15.0, 12.0, 15.0), 2.0, Palette.PAPER, Palette.PAPER_LOW)
	pen.ring(Vector2(left + 138.0, top - 8.0), 4.0, Palette.PAPER_LOW, 2.0)
	pen.box(Rect2(left + 148.0, top - 19.0, 13.0, 19.0), 2.0, Palette.fade(Palette.GLASS, 0.55))
	pen.box(Rect2(left + 148.0, top - 9.0, 13.0, 9.0), 1.0, Palette.ALU_LOW)
	pen.box(Rect2(left + 147.0, top - 21.0, 15.0, 4.0), 1.0, Palette.STEEL_EDGE)
	var screen: Rect2 = RoomPlan.SCREEN
	pen.box(
			Rect2(screen.get_center().x - 5.0, screen.end.y + 4.0, 10.0, 8.0), 0.0,
			Palette.STEEL_HIGH)
	pen.box(Rect2(screen.get_center().x - 18.0, top - 3.0, 36.0, 3.0), 1.0, Palette.STEEL_EDGE)
	pen.box(screen.grow(4.0), 3.0, Palette.PLASTIC_HIGH, Palette.STEEL)
	pen.box(screen, 1.0, Palette.PLASTIC)
	pen.box(
			Rect2(screen.position.x - 62.0, top - 4.0, 52.0, 4.0), 1.0, Palette.STEEL_HIGH,
			Palette.STEEL)


func _carton(pen: PartPen, box: Rect2) -> void:
	pen.box(box, 1.0, Palette.CARTON, Palette.CARTON_LOW)
	pen.box(
			Rect2(box.get_center().x - 4.0, box.position.y, 8.0, box.size.y), 0.0,
			Palette.fade(Palette.PAPER, 0.55))
	pen.frame(box, 1.0, Palette.CARTON_LOW)


## The lamp above the workbench. `RoomLight` draws its light.
func _lamp(pen: PartPen) -> void:
	var lamp: Vector2 = RoomPlan.LAMP
	var top: float = minf(64.0, -pen.origin.y + 64.0)
	pen.line(Vector2(lamp.x, top), Vector2(lamp.x, lamp.y - 34.0), Palette.RUBBER, 2.0)
	pen.box(Rect2(lamp.x - 7.0, lamp.y - 40.0, 14.0, 12.0), 2.0, Palette.STEEL_EDGE, Palette.STEEL)
	pen.shape(PackedVector2Array([
		lamp + Vector2(-13.0, -30.0), lamp + Vector2(13.0, -30.0),
		lamp + Vector2(38.0, -4.0), lamp + Vector2(-38.0, -4.0),
	]), Palette.ENAMEL)
	pen.shape(PackedVector2Array([
		lamp + Vector2(-13.0, -30.0), lamp + Vector2(-4.0, -30.0),
		lamp + Vector2(-12.0, -4.0), lamp + Vector2(-38.0, -4.0),
	]), Palette.ENAMEL.lightened(0.18))
	pen.box(Rect2(lamp.x - 39.0, lamp.y - 6.0, 78.0, 4.0), 2.0, Palette.PAPER, Palette.PAPER_LOW)


## The cartons of the last delivery, next to the door.
func _boxes(pen: PartPen) -> void:
	_carton(pen, Rect2(922.0, 508.0, 78.0, 58.0))
	_carton(pen, Rect2(934.0, 470.0, 52.0, 38.0))
	var arrow: Vector2 = Vector2(946.0, 540.0)
	for index: int in 2:
		var at: Vector2 = arrow + Vector2(float(index) * 11.0, 0.0)
		pen.line(at, at + Vector2(0.0, -12.0), Palette.CARTON_LOW, 2.0)
		var head: PackedVector2Array = PackedVector2Array([
			at + Vector2(-3.5, -8.0), at + Vector2(0.0, -12.0), at + Vector2(3.5, -8.0),
		])
		pen.path(head, Palette.CARTON_LOW, 2.0)


## The lawnmower. It is in each photo of the garage.
func _mower(pen: PartPen) -> void:
	var base: float = 596.0
	# The handle and the bag for the grass.
	var handle: PackedVector2Array = PackedVector2Array([
		Vector2(1184.0, base - 34.0), Vector2(1236.0, base - 118.0), Vector2(1222.0, base - 126.0),
	])
	pen.path(handle, Palette.STEEL, 5.0)
	pen.path(handle, Palette.STEEL_EDGE, 2.0)
	pen.path(
			PackedVector2Array([Vector2(1216.0, base - 129.0), Vector2(1230.0, base - 121.0)]),
			Palette.RUBBER, 7.0)
	pen.box(Rect2(1186.0, base - 70.0, 48.0, 54.0), 14.0, Palette.STEEL_HIGH, Palette.STEEL_DARK)
	pen.columns(
			Rect2(1192.0, base - 62.0, 36.0, 40.0), 9.0, Palette.fade(Palette.STEEL_DARK, 0.6), 1.0)
	# The body, the motor, and the wheels.
	pen.shape(PackedVector2Array([
		Vector2(1096.0, base - 12.0), Vector2(1104.0, base - 34.0), Vector2(1186.0, base - 40.0),
		Vector2(1196.0, base - 12.0),
	]), Palette.MOWER_LOW)
	pen.shape(PackedVector2Array([
		Vector2(1100.0, base - 22.0), Vector2(1106.0, base - 34.0), Vector2(1184.0, base - 39.0),
		Vector2(1190.0, base - 24.0),
	]), Palette.MOWER)
	var motor: Rect2 = Rect2(1124.0, base - 62.0, 44.0, 26.0)
	pen.box(motor, 4.0, Palette.STEEL_EDGE, Palette.STEEL)
	pen.rows(motor.grow_individual(-4.0, -12.0, -4.0, -3.0), 4.0, Palette.STEEL_DARK, 1.0)
	pen.box(Rect2(1138.0, base - 68.0, 16.0, 7.0), 2.0, Palette.RUBBER)
	pen.disc(Vector2(1160.0, base - 56.0), 3.0, Palette.WARN)
	for x: float in [1112.0, 1182.0]:
		pen.disc(Vector2(x, base - 13.0), 13.0, Palette.RUBBER)
		pen.ring(Vector2(x, base - 13.0), 9.0, Palette.STEEL_HIGH, 1.5)
		pen.disc(Vector2(x, base - 13.0), 4.5, Palette.ALU)


## A stool in front of the workbench.
func _stool(pen: PartPen) -> void:
	var seat: Vector2 = Vector2(150.0, 520.0)
	for leg: float in [-17.0, 17.0]:
		pen.line(
				seat + Vector2(leg * 0.7, 6.0), Vector2(seat.x + leg * 1.25, 604.0), Palette.STEEL,
				4.0)
		pen.line(
				seat + Vector2(leg * 0.7, 6.0), Vector2(seat.x + leg * 1.25, 604.0),
				Palette.STEEL_EDGE, 1.5)
	pen.line(Vector2(seat.x - 18.0, 574.0), Vector2(seat.x + 18.0, 574.0), Palette.STEEL_EDGE, 2.5)
	pen.box(Rect2(seat.x - 27.0, seat.y - 2.0, 54.0, 10.0), 5.0, Palette.WOOD_HIGH, Palette.WOOD)
	pen.box(Rect2(seat.x - 27.0, seat.y + 5.0, 54.0, 3.0), 1.5, Palette.WOOD_LOW)
