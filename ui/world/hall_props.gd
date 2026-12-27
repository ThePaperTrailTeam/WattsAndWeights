class_name HallProps
extends RefCounted
## The things of the hall that the game builds itself: the shell of the old cold store, the coolers, the hooks,
## the servers, and the things of the control room. All functions are static. The materials are of the kinds
## that the garage and the office use, so the graphics card needs no new program for this room.

const INSIDE: Color = Color(0.3, 0.31, 0.32)
## The width of one insulated panel, and the joint between two of them.
const PANEL: float = 1.15
const JOINT: float = 0.008

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _slots: Dictionary[String, StandardMaterial3D] = {}


# ------------------------------------------------------------------- the materials

static func panel() -> StandardMaterial3D:
	return OfficeProps.wall(Color(0.7, 0.735, 0.725), 0.55)


static func dark() -> StandardMaterial3D:
	return WorldMats.ink(Color(0.05, 0.055, 0.055))


## The steel plates at the foot of the walls. The brush lines are flat.
static func kick_steel() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.4, 0.42, 0.43), 0.46, 0.4, 10.0, 0.1, Vector3(1.0, 18.0, 1.0))


## The aluminum of the coolers. It has a fine grain only, so it has no large soft spots.
static func aluminum() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.54, 0.56, 0.57), 0.5, 0.35, 24.0, 0.05, Vector3(30.0, 30.0, 30.0))


## The paint of the racks. It is lighter than in the office, because the hall has no window.
static func rack_steel() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.2, 0.212, 0.225), 0.5, 0.15, 5.0, 0.1, 9.0)


static func server_steel() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.115, 0.122, 0.132), 0.42, 0.3, 5.0, 0.08, 9.0)


static func foam() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.78, 0.79, 0.77), 0.85, 0.0, 3.0, 0.3, 12.0)


static func insulation() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.045, 0.047, 0.05), 0.9, 0.0, 8.0, 0.2, 14.0)


## A surface of `server_front` that the room gives its own light: `first`, `bar`, or `status`.
static func slot(name: String) -> StandardMaterial3D:
	if not _slots.has(name):
		_slots[name] = WorldMats.lamp(Color.BLACK, 0.0)
	return _slots[name]


## Gives each surface of a mesh that has the dark steel of the office the paint of the racks of the hall.
static func lighten(node: MeshInstance3D) -> void:
	for surface: int in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(surface) == OfficeProps.steel_dark():
			node.set_surface_override_material(surface, rack_steel())


# ------------------------------------------------------------------- the shell

## A wall of insulated panels in the plane Z = 0 of its place. It goes from X = 0 to `long`. `hole` is an opening.
static func panel_wall(b: WorldBatch, base: Transform3D, long: float, high: float, hole: Rect2 = Rect2()) -> void:
	if hole.size.x <= 0.0:
		b.box(Vector3(long, high, 0.02), dark(), Vector3(long / 2.0, high / 2.0, -0.13), 0.0, Vector3.ZERO, base)
	for index: int in ceili(long / PANEL):
		var from: float = float(index) * PANEL
		var to: float = minf(from + PANEL, long)
		var a: float = clampf(hole.position.x, from, to)
		var c: float = clampf(hole.end.x, from, to)
		var parts: Array[Rect2] = []
		if hole.size.x <= 0.0 or c <= a:
			parts.append(Rect2(from, 0.0, to - from, high))
		else:
			if a - from > 0.001:
				parts.append(Rect2(from, 0.0, a - from, high))
			if to - c > 0.001:
				parts.append(Rect2(c, 0.0, to - c, high))
			parts.append(Rect2(a, 0.0, c - a, hole.position.y))
			parts.append(Rect2(a, hole.end.y, c - a, high - hole.end.y))
		for part: Rect2 in parts:
			# The joint is only at the two edges of a full panel.
			var x0: float = part.position.x + (JOINT / 2.0 if is_equal_approx(part.position.x, from) else 0.0)
			var x1: float = part.end.x - (JOINT / 2.0 if is_equal_approx(part.end.x, to) else 0.0)
			b.box(Vector3(x1 - x0, part.size.y, 0.12), panel(), Vector3((x0 + x1) / 2.0, part.get_center().y, -0.06), 0.003 if parts.size() == 1 else 0.0, Vector3.ZERO, base)
		# The joint has a dark seal, and it does not go through the wall.
		if index > 0 and (hole.size.x <= 0.0 or from < hole.position.x or from > hole.end.x):
			b.box(Vector3(JOINT + 0.004, high, 0.05), dark(), Vector3(from, high / 2.0, -0.04), 0.0, Vector3.ZERO, base)


## The steel plate, the round foot, and the wooden rail of a wall. The rail begins at `rail_from`, and a
## wall with no rail gives its full length.
static func wall_foot(b: WorldBatch, base: Transform3D, long: float, rail_from: float) -> void:
	var band: float = HallLayout.BAND
	b.box(Vector3(long, band, 0.004), kick_steel(), Vector3(long / 2.0, band / 2.0, 0.002), 0.0, Vector3.ZERO, base)
	b.box(Vector3(long, 0.012, 0.007), OfficeProps.zinc(), Vector3(long / 2.0, band, 0.0035), 0.002, Vector3.ZERO, base)
	b.box(Vector3(long, 0.1, 0.05), WorldMats.paint(Color(0.27, 0.29, 0.3), 0.7), Vector3(long / 2.0, 0.035, 0.012), 0.02, Vector3.ZERO, base)
	for index: int in int(long / 0.575):
		for y: float in [0.13, band - 0.04]:
			b.rod(0.006, 0.003, OfficeProps.chrome(), Vector3(0.28 + float(index) * 0.575, y, 0.005), Vector3(90.0, 0.0, 0.0), 8, base)
	if rail_from < long:
		b.box(Vector3(long - rail_from, 0.16, 0.045), WorldMats.scan("wood_table_worn", "1k", 0.6, Color(0.7, 0.66, 0.6)), Vector3((long + rail_from) / 2.0, 0.86, 0.055), 0.008, Vector3.ZERO, base)
		for index: int in int(long / PANEL):
			var at: float = 0.575 + float(index) * PANEL
			if at < rail_from:
				continue
			b.box(Vector3(0.06, 0.12, 0.034), OfficeProps.zinc(), Vector3(at, 0.86, 0.017), 0.002, Vector3.ZERO, base)
			b.rod(0.011, 0.006, OfficeProps.chrome(), Vector3(at, 0.86, 0.079), Vector3(90.0, 0.0, 0.0), 10, base)


## The gutter in the floor from the left wall to its trap: a frame, a dark ditch, and a grate in pieces.
static func drain(b: WorldBatch) -> void:
	var z: float = HallLayout.DRAIN_Z
	var from: float = HallLayout.ROOM.position.x
	var to: float = HallLayout.DRAIN_TO
	var wide: float = HallLayout.DRAIN_WIDE
	var long: float = to - from
	b.box(Vector3(long, 0.002, wide), WorldMats.ink(Color(0.006, 0.007, 0.007)), Vector3((from + to) / 2.0, 0.0006, z), 0.0)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(long, 0.006, 0.026), OfficeProps.zinc(), Vector3((from + to) / 2.0, 0.002, z + side * wide / 2.0), 0.0015)
	# The grate has pieces of half a meter. One is newer than the others.
	for piece: int in int(long / 0.5):
		var x: float = from + float(piece) * 0.5
		var metal: StandardMaterial3D = OfficeProps.chrome() if piece == 9 else OfficeProps.zinc()
		b.add(WorldKit.box_row(Vector3(0.007, 0.006, wide - 0.03), 19, Vector3(0.025, 0.0, 0.0)), metal, Transform3D(Basis.IDENTITY, Vector3(x + 0.025, 0.0032, z)))
		for side: float in [-0.055, 0.055]:
			b.box(Vector3(0.49, 0.005, 0.006), metal, Vector3(x + 0.25, 0.0026, z + side), 0.0)
	# The trap: a square lid with holes and two grips.
	var trap: Vector3 = Vector3(to + 0.17, 0.0, z)
	b.box(Vector3(0.38, 0.007, 0.38), OfficeProps.zinc(), trap + Vector3(0.0, 0.0022, 0.0), 0.002)
	b.box(Vector3(0.32, 0.003, 0.32), WorldMats.holes(Color(0.36, 0.37, 0.38), 0.03, 0.5, 0.6), trap + Vector3(0.0, 0.0052, 0.0), 0.001)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.07, 0.003, 0.02), WorldMats.ink(Color(0.01, 0.01, 0.01)), trap + Vector3(0.0, 0.0056, side * 0.12), 0.0)


# ------------------------------------------------------------------- the old cold store

## One of the two large coolers of the fish. `base` is its middle, and it blows to +Z.
static func cooler(b: WorldBatch, base: Transform3D, seed_value: int) -> void:
	var size: Vector3 = HallLayout.COOLER
	var alu: StandardMaterial3D = aluminum()
	b.box(size, alu, Vector3.ZERO, 0.012, Vector3.ZERO, base)
	# The folds of the sheets, the tray for the water, and the fins at the two ends.
	for x: float in [-size.x / 2.0 + 0.012, -0.4, 0.4, size.x / 2.0 - 0.012]:
		b.box(Vector3(0.022, size.y - 0.02, 0.012), alu, Vector3(x, 0.0, size.z / 2.0), 0.003, Vector3.ZERO, base)
		for y: float in [-0.27, 0.27]:
			b.rod(0.006, 0.004, OfficeProps.chrome(), Vector3(x, y, size.z / 2.0 + 0.007), Vector3(90.0, 0.0, 0.0), 8, base)
	b.box(Vector3(size.x + 0.06, 0.05, size.z + 0.08), alu, Vector3(0.0, -size.y / 2.0 - 0.02, 0.0), 0.01, Vector3.ZERO, base)
	for side: float in [-1.0, 1.0]:
		b.add(WorldKit.box_row(Vector3(0.004, 0.44, 0.006), 26, Vector3(0.0, 0.0, 0.018)), OfficeProps.black(), base * Transform3D(Basis.IDENTITY, Vector3(side * (size.x / 2.0 + 0.001), 0.02, -0.23)))
		b.box(Vector3(0.05, 0.03, size.z), OfficeProps.zinc(), Vector3(side * 1.12, size.y / 2.0 + 0.015, 0.0), 0.003, Vector3.ZERO, base)
		for z: float in [-0.2, 0.2]:
			var up: float = HallLayout.ROOM.end.y - HallLayout.COOLER_Y - size.y / 2.0
			b.rod(0.007, up, OfficeProps.zinc(), Vector3(side * 1.12, size.y / 2.0 + up / 2.0, z), Vector3.ZERO, 8, base)
	for fan: int in 3:
		var at: Transform3D = base * Transform3D(Basis.IDENTITY, Vector3(-0.8 + float(fan) * 0.8, 0.01, size.z / 2.0 + 0.002))
		b.add(WorldKit.lathe(PackedVector2Array([Vector2(0.25, 0.0), Vector2(0.285, 0.0), Vector2(0.282, 0.035), Vector2(0.268, 0.05), Vector2(0.256, 0.046), Vector2(0.25, 0.0)]), 40), WorldMats.paint(Color(0.11, 0.115, 0.12), 0.55), at * WorldBatch.place(Vector3.ZERO, Vector3(90.0, 0.0, 0.0)))
		b.rod(0.255, 0.004, WorldMats.ink(Color(0.012, 0.013, 0.014)), Vector3(0.0, 0.0, 0.002), Vector3(90.0, 0.0, 0.0), 40, at)
		b.add(WorldKit.fan_blades(5, 0.06, 0.245, 0.022), WorldMats.paint(Color(0.17, 0.18, 0.185), 0.6), at * WorldBatch.place(Vector3(0.0, 0.0, 0.018), Vector3(0.0, 0.0, 31.0 * float(fan) + 17.0 * float(seed_value))))
		b.rod(0.065, 0.034, OfficeProps.black(), Vector3(0.0, 0.0, 0.02), Vector3(90.0, 0.0, 0.0), 24, at)
		for wire: int in 5:
			b.add(OfficeProps.ring(0.08 + 0.043 * float(wire), 0.0022, 40), OfficeProps.zinc(), at * WorldBatch.place(Vector3(0.0, 0.0, 0.054)))
		for bar: int in 4:
			b.box(Vector3(0.51, 0.005, 0.005), OfficeProps.zinc(), Vector3(0.0, 0.0, 0.051), 0.0, Vector3(0.0, 0.0, 45.0 * float(bar) + 8.0), at)
	# The plate of the maker.
	b.box(Vector3(0.16, 0.06, 0.002), WorldMats.ink(Color(0.12, 0.2, 0.34)), Vector3(0.4 + 0.12, -0.255, size.z / 2.0 + 0.002), 0.0, Vector3.ZERO, base)


## The pipes of a cooler, in the space of the room. Two cold pipes with foam go up through the ceiling. The
## water of the tray goes down the wall and into a cup on a pipe that ends in the floor.
static func cooler_pipes(b: WorldBatch, index: int) -> void:
	var side: float = signf(HallLayout.COOLER_X[index])
	var x: float = HallLayout.COOLER_X[index] + side * 1.36
	var y: float = HallLayout.COOLER_Y
	var top: float = HallLayout.ROOM.end.y
	for pipe: int in 2:
		var z: float = 0.32 + float(pipe) * 0.11
		var thick: float = 0.03 - 0.009 * float(pipe)
		b.add(WorldKit.tube(PackedVector3Array([
			Vector3(x - side * 0.12, y + 0.1 - 0.14 * float(pipe), z), Vector3(x - side * 0.03, y + 0.1 - 0.14 * float(pipe), z), Vector3(x + side * 0.02, y + 0.14 - 0.14 * float(pipe), z),
			Vector3(x + side * 0.035, y + 0.24 - 0.14 * float(pipe), z), Vector3(x + side * 0.035, top + 0.02, z),
		]), thick, 12, 0.03), insulation())
		b.rod(thick + 0.03, 0.012, OfficeProps.zinc(), Vector3(x + side * 0.035, top - 0.006, z), Vector3.ZERO, 20)
	var gray: StandardMaterial3D = WorldMats.paint(Color(0.4, 0.42, 0.42), 0.5, 0.0, 5.0, 0.05, 6.0)
	var low: float = 0.34
	b.add(WorldKit.tube(PackedVector3Array([
		Vector3(x - side * 0.18, y - 0.36, 0.2), Vector3(x - side * 0.18, y - 0.42, 0.19), Vector3(x - side * 0.15, y - 0.46, 0.13), Vector3(x - side * 0.05, y - 0.49, 0.07), Vector3(x, y - 0.54, 0.05), Vector3(x, y - 0.64, 0.05),
		Vector3(x, low, 0.05),
	]), 0.017, 12, 0.03), gray)
	for clip: float in [0.9, 1.7, 2.5]:
		b.box(Vector3(0.06, 0.022, 0.03), OfficeProps.zinc(), Vector3(x, clip, 0.02), 0.003)
		b.rod(0.021, 0.02, OfficeProps.zinc(), Vector3(x, clip, 0.05), Vector3.ZERO, 14)
	b.add(WorldKit.lathe(PackedVector2Array([Vector2(0.018, 0.0), Vector2(0.024, 0.0), Vector2(0.05, 0.07), Vector2(0.053, 0.07), Vector2(0.053, 0.074), Vector2(0.047, 0.074), Vector2(0.018, 0.004)]), 20), gray, Transform3D(Basis.IDENTITY, Vector3(x, 0.26, 0.055)))
	b.rod(0.021, 0.27, gray, Vector3(x, 0.135, 0.055), Vector3.ZERO, 14)
	b.rod(0.045, 0.01, gray, Vector3(x, 0.006, 0.055), Vector3.ZERO, 18)


## The rail for the fish boxes below the ceiling, with its hangers and the hooks that nobody took down.
static func fish_rail(b: WorldBatch, x: float, hooks: Array[float]) -> void:
	var top: float = HallLayout.ROOM.end.y
	var long: float = HallLayout.ROOM.size.z
	b.box(Vector3(0.012, 0.11, long), OfficeProps.zinc(), Vector3(x, top - 0.3, long / 2.0), 0.002)
	for y: float in [-0.352, -0.248]:
		b.box(Vector3(0.06, 0.01, long), OfficeProps.zinc(), Vector3(x, top + y, long / 2.0), 0.002)
	for index: int in 5:
		var z: float = 1.2 + 2.2 * float(index)
		b.rod(0.01, 0.25, OfficeProps.zinc(), Vector3(x, top - 0.12, z), Vector3.ZERO, 8)
		b.box(Vector3(0.12, 0.008, 0.12), OfficeProps.zinc(), Vector3(x, top - 0.004, z), 0.001)
	for z: float in hooks:
		b.box(Vector3(0.075, 0.05, 0.045), OfficeProps.black(), Vector3(x, top - 0.35, z), 0.006)
		for wheel: float in [-0.026, 0.026]:
			b.rod(0.018, 0.012, OfficeProps.chrome(), Vector3(x + wheel, top - 0.33, z), Vector3(0.0, 0.0, 90.0), 14)
		var points: PackedVector3Array = PackedVector3Array([Vector3(x, top - 0.37, z), Vector3(x, top - 0.6, z)])
		for step: int in range(1, 12):
			var a: float = PI * 1.25 * float(step) / 11.0
			points.append(Vector3(x, top - 0.6 - sin(a) * 0.065, z + 0.06 - cos(a) * 0.06))
		b.add(WorldKit.tube(points, 0.006, 8, 0.01), OfficeProps.chrome())


## The large sliding door of the cold store, in the space of its wall: it looks to +Z, and its rail goes to +X.
static func cold_door(b: WorldBatch, base: Transform3D) -> void:
	var size: Vector2 = HallLayout.DOOR
	var body: StandardMaterial3D = WorldMats.paint(Color(0.6, 0.64, 0.64), 0.5, 0.1, 5.0, 0.1, 2.0)
	b.box(Vector3(size.x, size.y, 0.11), body, Vector3(0.0, size.y / 2.0 + 0.03, 0.075), 0.03, Vector3.ZERO, base)
	b.box(Vector3(size.x - 0.24, size.y - 0.26, 0.01), body, Vector3(0.0, size.y / 2.0 + 0.05, 0.131), 0.004, Vector3.ZERO, base)
	b.box(Vector3(size.x + 0.02, 0.05, 0.05), insulation(), Vector3(0.0, 0.03, 0.05), 0.01, Vector3.ZERO, base)
	b.box(Vector3(size.x * 1.88, 0.1, 0.06), OfficeProps.zinc(), Vector3(size.x * 0.43, size.y + 0.23, 0.1), 0.006, Vector3.ZERO, base)
	for x: float in [-0.75, 0.75]:
		b.box(Vector3(0.09, 0.34, 0.03), OfficeProps.zinc(), Vector3(x, size.y + 0.05, 0.15), 0.004, Vector3.ZERO, base)
		b.rod(0.05, 0.03, OfficeProps.black(), Vector3(x, size.y + 0.23, 0.15), Vector3(90.0, 0.0, 0.0), 20, base)
	b.box(Vector3(size.x - 0.1, 0.5, 0.004), OfficeProps.zinc(), Vector3(0.0, 0.34, 0.138), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.1, 0.24, 0.03), OfficeProps.chrome(), Vector3(0.8, 1.18, 0.145), 0.01, Vector3.ZERO, base)
	b.rod(0.016, 0.44, WorldMats.paint(Color(0.5, 0.05, 0.03), 0.4), Vector3(0.8, 1.3, 0.205), Vector3(24.0, 0.0, 0.0), 14, base)


## The lamp above the old door: a bowl of steel on a bent pipe. `lit` is its bulb.
static func door_lamp(b: WorldBatch, base: Transform3D, lit: Material) -> void:
	var green: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.13, 0.1), 0.35, 0.1, 5.0, 0.08, 6.0)
	b.add(WorldKit.tube(PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.03, 0.12), Vector3(0.0, 0.1, 0.26), Vector3(0.0, 0.09, 0.36), Vector3(0.0, 0.0, 0.4)]), 0.012, 10, 0.02), green, base)
	b.rod(0.05, 0.012, green, Vector3(0.0, 0.0, 0.006), Vector3(90.0, 0.0, 0.0), 18, base)
	b.add(WorldKit.lathe(PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.05, -0.03), Vector2(0.16, -0.11), Vector2(0.165, -0.13), Vector2(0.155, -0.125), Vector2(0.045, -0.04), Vector2(0.0, -0.035)]), 28), green, base * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.4)))
	b.rod(0.032, 0.06, lit, Vector3(0.0, -0.075, 0.4), Vector3.ZERO, 14, base)


## A tube lamp of the ceiling: a long body on two rods, and the tube below it.
static func tube_lamp(b: WorldBatch, at: Vector3, lit: Material) -> void:
	var long: float = HallLayout.TUBE_LONG
	var top: float = HallLayout.ROOM.end.y
	b.box(Vector3(0.13, 0.07, long), OfficeProps.white_plastic(), at + Vector3(0.0, 0.04, 0.0), 0.018)
	b.box(Vector3(0.09, 0.03, long - 0.06), lit, at, 0.012)
	for end: float in [-1.0, 1.0]:
		b.box(Vector3(0.13, 0.085, 0.03), OfficeProps.white_plastic(), at + Vector3(0.0, 0.032, end * (long / 2.0 - 0.012)), 0.01)
		b.rod(0.005, top - at.y - 0.07, OfficeProps.zinc(), Vector3(at.x, (top + at.y + 0.07) / 2.0, at.z + end * 0.5), Vector3.ZERO, 8)


# ------------------------------------------------------------------- the racks

## The front of a server case. Its origin is the middle of the front, as in `RackModel`. The room gives a
## light to the surfaces of `slot`: `first` is the first light bar, `bar` the other three, and `status` the
## small lights of the two supplies.
static func server_front() -> ArrayMesh:
	if _meshes.has("server"):
		return _meshes["server"]
	var b: WorldBatch = WorldBatch.new()
	var tall: float = OfficeLayout.pc_size().y - 0.002
	var steel: StandardMaterial3D = server_steel()
	var alu: StandardMaterial3D = WorldMats.coat(Color(0.5, 0.51, 0.53), 0.38, 0.7, 8.0, 0.08, Vector3(20.0, 2.0, 1.0))
	b.box(Vector3(0.44, tall, HallLayout.SERVER_DEEP - 0.01), WorldMats.paint(INSIDE, 0.4, 0.7, 6.0, 0.08, 8.0), Vector3(0.0, 0.0, -HallLayout.SERVER_DEEP / 2.0), 0.002)
	b.box(Vector3(OfficeLayout.PLATE, tall, 0.004), steel, Vector3(0.0, 0.0, 0.002), 0.001)
	# Four inlets, one for each card, behind a deep honeycomb.
	for card: int in 4:
		var x: float = -0.153 + float(card) * 0.088
		b.box(Vector3(0.082, tall - 0.03, 0.022), steel, Vector3(x, 0.0, 0.012), 0.003)
		b.box(Vector3(0.07, tall - 0.044, 0.0024), WorldMats.holes(Color(0.3, 0.31, 0.32), 0.0085, 0.45, 0.6), Vector3(x - 0.003, 0.0, 0.0234), 0.0)
		b.box(Vector3(0.0105, tall - 0.046, 0.002), slot("rim"), Vector3(x + 0.0372, 0.0, 0.0234), 0.0)
		b.box(Vector3(0.0066, tall - 0.05, 0.003), slot("first" if card == 0 else "bar"), Vector3(x + 0.0372, 0.0, 0.0245), 0.001)
	# The two supplies, with their handles.
	for supply: int in 2:
		var y: float = tall * (-0.23 + 0.46 * float(supply))
		b.box(Vector3(0.05, tall * 0.42, 0.018), alu, Vector3(0.196, y, 0.011), 0.002)
		b.box(Vector3(0.038, tall * 0.2, 0.002), WorldMats.holes(Color(0.4, 0.41, 0.42), 0.006, 0.4, 0.8), Vector3(0.194, y - 0.008, 0.0205), 0.0)
		b.box(Vector3(0.034, 0.006, 0.022), OfficeProps.black(), Vector3(0.194, y + 0.026, 0.03), 0.002)
		b.box(Vector3(0.007, 0.007, 0.002), slot("status"), Vector3(0.215, y + 0.013, 0.0212), 0.0008)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.012, tall - 0.04, 0.008), alu, Vector3(side * 0.2335, 0.0, 0.036), 0.003)
		for end: float in [-1.0, 1.0]:
			b.box(Vector3(0.012, 0.01, 0.036), alu, Vector3(side * 0.2335, end * (tall / 2.0 - 0.027), 0.02), 0.002)
	_meshes["server"] = b.commit()
	return _meshes["server"]


## A plate of one unit between two servers, with its two screws. Its origin is the middle of its low edge.
static func filler() -> ArrayMesh:
	if not _meshes.has("filler"):
		var b: WorldBatch = WorldBatch.new()
		b.box(Vector3(OfficeLayout.PLATE, OfficeLayout.UNIT - 0.0015, 0.002), rack_steel(), Vector3(0.0, OfficeLayout.UNIT / 2.0, 0.001), 0.0008)
		for side: float in [-1.0, 1.0]:
			b.rod(0.0045, 0.0028, OfficeProps.chrome(), Vector3(side * 0.2335, OfficeLayout.UNIT / 2.0, 0.003), Vector3(90.0, 0.0, 0.0), 10)
		_meshes["filler"] = b.commit()
	return _meshes["filler"]


## The network cable of one server: out of the gap below it, up at the post, and to a port of the switch.
static func rack_cable(b: WorldBatch, rack: int, place: int) -> void:
	var colors: Array[Color] = [Color(0.04, 0.17, 0.44), Color(0.03, 0.3, 0.34), Color(0.5, 0.37, 0.04), Color(0.42, 0.42, 0.4)]
	var x: float = HallLayout.rack_x(rack)
	var front: float = HallLayout.RACK_FRONT
	var y: float = OfficeLayout.unit_y(HallLayout.server_unit(place)) - 0.02
	var port: Vector3 = HallLayout.unit_place(rack, HallLayout.SWITCH_UNIT) * OfficeProps.port_at(place)
	var side: float = x - 0.262 - float(place % 2) * 0.0066
	@warning_ignore("integer_division")
	var out: float = front + 0.02 + float(place / 2) * 0.0068
	var sag: float = 0.007 + 0.013 * GaragePlan.chance(place + 3, rack + 2)
	var curve: Curve3D = Curve3D.new()
	curve.add_point(Vector3(x - 0.2, y, front + 0.001), Vector3.ZERO, Vector3(-0.006, 0.0, 0.02))
	curve.add_point(Vector3(side, y + 0.07, out), Vector3(0.0, -0.06, 0.0), Vector3(0.0, 0.05, 0.0))
	for tie: float in [0.62, 1.02, 1.42]:
		if tie > y + 0.14:
			curve.add_point(Vector3(side + 0.002, tie, out), Vector3(0.0, -0.06, 0.0), Vector3(0.0, 0.06, 0.0))
	curve.add_point(Vector3(side - sag * 0.3, port.y - 0.09, out + sag * 0.4), Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.05, 0.0))
	curve.add_point(port + Vector3(0.0, 0.0, 0.012), Vector3(-0.012, -0.03, 0.05), Vector3.ZERO)
	b.add(WorldKit.tube(curve.tessellate(4, 3.0), 0.0029, 7, 0.014), WorldMats.paint(colors[place], 0.5, 0.0, 5.0, 0.05, 9.0))
	b.box(Vector3(0.0112, 0.009, 0.018), WorldMats.paint(Color(0.55, 0.57, 0.58), 0.25), port + Vector3(0.0, 0.0, 0.007), 0.0012)
	b.rod(0.006, 0.003, OfficeProps.black(), Vector3(x - 0.2, y, front + 0.0025), Vector3(90.0, 0.0, 0.0), 10)


## The ties that hold the cables of a rack at its post.
static func cable_ties(b: WorldBatch, rack: int) -> void:
	var x: float = HallLayout.rack_x(rack)
	for tie: float in [0.62, 1.02, 1.42]:
		b.box(Vector3(0.022, 0.005, 0.024), OfficeProps.black(), Vector3(x - 0.265, tie, HallLayout.RACK_FRONT + 0.0225), 0.002, Vector3(0.0, 0.0, 4.0 - tie * 5.0))
		b.box(Vector3(0.008, 0.007, 0.006), OfficeProps.black(), Vector3(x - 0.257, tie, HallLayout.RACK_FRONT + 0.036), 0.001)


## The cooling unit of one rack. It stands on the rack, blows down in front of the servers, and has two pipes
## to the wall. Its origin is the middle of the top edge of the front of the rack. `lit` is its small light.
static func rack_cooling(b: WorldBatch, base: Transform3D, lit: Material) -> void:
	var size: Vector3 = Vector3(0.54, 0.17, 0.6)
	var shell: StandardMaterial3D = WorldMats.paint(Color(0.55, 0.57, 0.57), 0.45, 0.05, 5.0, 0.06, 7.0)
	var mid: Vector3 = Vector3(0.0, 0.012 + size.y / 2.0, -0.06 - size.z / 2.0)
	b.box(size, shell, mid, 0.008, Vector3.ZERO, base)
	var face: float = -0.06
	b.box(Vector3(0.44, 0.112, 0.004), WorldMats.ink(Color(0.015, 0.016, 0.017)), Vector3(-0.03, mid.y, face), 0.0, Vector3.ZERO, base)
	# Each blade leans, and the row of the blades stands upright.
	var lean: float = deg_to_rad(24.0)
	b.add(WorldKit.box_row(Vector3(0.44, 0.0022, 0.022), 9, Vector3(0.0, cos(lean), -sin(lean)) * 0.0135), shell, base * Transform3D(Basis(Vector3.RIGHT, lean), Vector3(-0.03, mid.y - 0.054, face + 0.004)))
	b.box(Vector3(0.05, 0.026, 0.003), WorldMats.screen_glass(), Vector3(0.228, mid.y + 0.03, face + 0.001), 0.001, Vector3.ZERO, base)
	b.box(Vector3(0.012, 0.007, 0.002), lit, Vector3(0.228, mid.y + 0.03, face + 0.003), 0.0005, Vector3.ZERO, base)
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.12, -0.6]:
			b.box(Vector3(0.05, 0.014, 0.05), OfficeProps.black(), Vector3(x, 0.006, z), 0.003, Vector3.ZERO, base)
	# The two pipes go from its back into the wall.
	var back: float = face - size.z
	for pipe: int in 2:
		var x: float = -0.1 + float(pipe) * 0.09
		var far: float = -HallLayout.RACK_FRONT + 0.006
		b.add(WorldKit.tube(PackedVector3Array([
			Vector3(x, mid.y, back + 0.01), Vector3(x, mid.y, back - 0.06), Vector3(x, mid.y + 0.03, back - 0.14), Vector3(x, mid.y + 0.06, back - 0.3), Vector3(x, mid.y + 0.06, far),
		]), 0.017 - 0.004 * float(pipe), 10, 0.03), insulation(), base)
		b.rod(0.032, 0.01, shell, Vector3(x, mid.y + 0.06, far), Vector3(90.0, 0.0, 0.0), 16, base)


# ------------------------------------------------------------------- the work place

## The workbench at the right wall: thick boards on a frame of steel, a lower board, and a board for tools.
static func bench(b: WorldBatch) -> void:
	var box: AABB = HallLayout.bench_box()
	var mid: Vector3 = box.get_center()
	var wood: StandardMaterial3D = WorldMats.scan("wood_table_worn", "1k", 0.55)
	var steel: StandardMaterial3D = WorldMats.paint(Color(0.06, 0.13, 0.2), 0.45, 0.25, 6.0, 0.14, 7.0)
	for plank: int in 3:
		var wide: float = box.size.x / 3.0
		b.box(Vector3(wide - 0.002, 0.045, box.size.z + (0.006 if plank == 1 else 0.0)), wood, Vector3(box.position.x + wide * (float(plank) + 0.5), box.end.y - 0.0225, mid.z), 0.004)
	for z: float in [box.position.z + 0.06, box.end.z - 0.06]:
		for x: float in [box.position.x + 0.06, box.end.x - 0.06]:
			b.box(Vector3(0.05, box.size.y - 0.05, 0.05), steel, Vector3(x, (box.size.y - 0.045) / 2.0 + 0.004, z), 0.005)
			b.box(Vector3(0.09, 0.006, 0.09), steel, Vector3(x, 0.003, z), 0.001)
			b.rod(0.009, 0.008, OfficeProps.zinc(), Vector3(x, 0.8, z + 0.027 * signf(z - mid.z)), Vector3(90.0, 0.0, 0.0), 6)
		for y: float in [0.22, 0.83]:
			b.box(Vector3(box.size.x - 0.16, 0.045, 0.03), steel, Vector3(mid.x, y, z), 0.004)
	for x: float in [box.position.x + 0.06, box.end.x - 0.06]:
		for y: float in [0.22, 0.83]:
			b.box(Vector3(0.03, 0.045, box.size.z - 0.16), steel, Vector3(x, y, mid.z), 0.004)
	b.box(Vector3(box.size.x - 0.08, 0.018, box.size.z - 0.1), WorldMats.scan("plywood", "1k", 0.6, Color(0.8, 0.74, 0.65)), Vector3(mid.x, 0.252, mid.z), 0.002)
	# The board of wood takes the place of the trolley rail, and the board with holes is above it.
	var wall: float = HallLayout.ROOM.end.x
	b.box(Vector3(box.size.z, 0.5, 0.036), WorldMats.scan("plywood", "1k", 0.9, Color(0.72, 0.62, 0.5)), Vector3(wall - 0.018, 1.035, mid.z), 0.002, Vector3(0.0, -90.0, 0.0))
	for z: float in [-0.5, 0.5]:
		b.box(Vector3(0.98, 0.5, 0.012), WorldMats.holes(Color(0.42, 0.3, 0.18), 0.0254, 0.7, 0.0), Vector3(wall - 0.02, 1.545, mid.z + z), 0.002, Vector3(0.0, -90.0, 0.0))
		for y: float in [1.33, 1.76]:
			for end: float in [-0.45, 0.45]:
				b.rod(0.007, 0.005, OfficeProps.zinc(), Vector3(wall - 0.027, y, mid.z + z + end), Vector3(0.0, 0.0, 90.0), 10)


## The old cart for fish boxes: two decks of steel on four wheels, with a bent grip at its left end.
static func cart(b: WorldBatch) -> void:
	var box: AABB = HallLayout.CART
	var mid: Vector3 = box.get_center()
	var paint: StandardMaterial3D = WorldMats.paint(Color(0.1, 0.24, 0.33), 0.5, 0.2, 5.0, 0.12, 7.0, 0.4)
	for y: float in [0.24, box.end.y - 0.012]:
		b.box(Vector3(box.size.x, 0.006, box.size.z), kick_steel(), Vector3(mid.x, y, mid.z), 0.001)
		for side: float in [-1.0, 1.0]:
			b.box(Vector3(box.size.x, 0.034, 0.022), paint, Vector3(mid.x, y, mid.z + side * (box.size.z / 2.0 - 0.011)), 0.004)
			b.box(Vector3(0.022, 0.034, box.size.z), paint, Vector3(mid.x + side * (box.size.x / 2.0 - 0.011), y, mid.z), 0.004)
	for x: float in [box.position.x + 0.03, box.end.x - 0.03]:
		for z: float in [box.position.z + 0.03, box.end.z - 0.03]:
			b.rod(0.014, box.end.y - 0.18, paint, Vector3(x, (box.end.y + 0.15) / 2.0, z), Vector3.ZERO, 12)
			b.box(Vector3(0.05, 0.02, 0.05), OfficeProps.zinc(), Vector3(x, 0.15, z), 0.002)
			b.box(Vector3(0.004, 0.09, 0.04), OfficeProps.zinc(), Vector3(x, 0.1, z - 0.02), 0.001)
			b.rod(0.055, 0.03, OfficeProps.black(), Vector3(x, 0.056, z + 0.012), Vector3(90.0, 0.0, 14.0), 20)
			b.rod(0.018, 0.034, OfficeProps.zinc(), Vector3(x, 0.056, z + 0.012), Vector3(90.0, 0.0, 14.0), 12)
	var x: float = box.position.x + 0.03
	b.add(WorldKit.tube(PackedVector3Array([
		Vector3(x, box.end.y - 0.02, box.position.z + 0.03), Vector3(x - 0.01, box.end.y + 0.08, box.position.z + 0.03), Vector3(x - 0.05, box.end.y + 0.13, box.position.z + 0.06), Vector3(x - 0.06, box.end.y + 0.14, box.position.z + 0.12),
		Vector3(x - 0.06, box.end.y + 0.14, box.end.z - 0.12), Vector3(x - 0.05, box.end.y + 0.13, box.end.z - 0.06), Vector3(x - 0.01, box.end.y + 0.08, box.end.z - 0.03), Vector3(x, box.end.y - 0.02, box.end.z - 0.03),
	]), 0.013, 12, 0.02), paint)


## A server with no lid. Its front looks to +Z. The person changes its cards.
static func open_server(b: WorldBatch, base: Transform3D) -> void:
	var gray: StandardMaterial3D = WorldMats.paint(Color(0.36, 0.37, 0.38), 0.45, 0.6, 6.0, 0.08, 8.0)
	b.box(Vector3(0.44, 0.003, 0.72), gray, Vector3(0.0, 0.002, 0.0), 0.0, Vector3.ZERO, base)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.003, 0.165, 0.72), gray, Vector3(side * 0.219, 0.085, 0.0), 0.0, Vector3.ZERO, base)
		b.box(Vector3(0.01, 0.002, 0.7), gray, Vector3(side * 0.215, 0.168, 0.0), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.44, 0.165, 0.003), gray, Vector3(0.0, 0.085, -0.36), 0.0, Vector3.ZERO, base)
	b.box(Vector3(OfficeLayout.PLATE, 0.172, 0.022), server_steel(), Vector3(0.0, 0.087, 0.36), 0.003, Vector3.ZERO, base)
	for card: int in 4:
		b.box(Vector3(0.072, 0.13, 0.003), WorldMats.holes(Color(0.3, 0.31, 0.32), 0.0085, 0.45, 0.6), Vector3(-0.15 + float(card) * 0.088, 0.087, 0.372), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.3, 0.002, 0.33), WorldMats.board(Vector2(0.3, 0.33)), Vector3(-0.05, 0.01, -0.17), 0.0, Vector3.ZERO, base)
	var gold: StandardMaterial3D = WorldMats.coat(Color(0.62, 0.5, 0.26), 0.36, 0.75, 8.0, 0.08, Vector3(3.0, 26.0, 1.0))
	# The second place is free: that card lies in front of the server.
	for card: int in [0, 2, 3]:
		var x: float = -0.16 + float(card) * 0.088
		b.box(Vector3(0.037, 0.112, 0.267), gold, Vector3(x, 0.075, -0.2), 0.003, Vector3.ZERO, base)
		b.box(Vector3(0.039, 0.004, 0.2), OfficeProps.black(), Vector3(x, 0.132, -0.2), 0.001, Vector3.ZERO, base)
	b.box(Vector3(0.012, 0.012, 0.09), OfficeProps.black(), Vector3(-0.072, 0.016, -0.2), 0.001, Vector3.ZERO, base)
	for fan: int in 4:
		var at: Vector3 = Vector3(-0.165 + float(fan) * 0.105, 0.075, 0.09)
		b.box(Vector3(0.094, 0.12, 0.038), OfficeProps.black(), at, 0.003, Vector3.ZERO, base)
		b.box(Vector3(0.03, 0.006, 0.012), WorldMats.paint(Color(0.45, 0.12, 0.03), 0.5), at + Vector3(0.0, 0.062, 0.0), 0.002, Vector3.ZERO, base)
	for stick: int in 8:
		b.box(Vector3(0.006, 0.032, 0.133), WorldMats.paint(Color(0.03, 0.12, 0.07), 0.5), Vector3(-0.13 + float(stick) * 0.012 + (0.14 if stick > 3 else 0.0), 0.028, 0.23), 0.001, Vector3.ZERO, base)
	b.box(Vector3(0.08, 0.05, 0.1), OfficeProps.zinc(), Vector3(-0.025, 0.035, 0.23), 0.003, Vector3.ZERO, base)
	b.add(WorldKit.box_row(Vector3(0.0012, 0.03, 0.098), 18, Vector3(0.0044, 0.0, 0.0)), OfficeProps.chrome(), base * Transform3D(Basis.IDENTITY, Vector3(-0.0625, 0.074, 0.23)))
	for cable: int in 3:
		var x: float = -0.16 + [0.0, 0.176, 0.264][cable]
		b.add(WorldKit.tube(PackedVector3Array([
			base * Vector3(x, 0.12, -0.07), base * Vector3(x, 0.14, -0.03), base * Vector3(x + 0.03, 0.145, 0.02), base * Vector3(0.19 - float(cable) * 0.006, 0.13, 0.04), base * Vector3(0.195, 0.05, -0.02), base * Vector3(0.195, 0.03, -0.2),
		]), 0.0045, 7, 0.015), OfficeProps.black())


# ------------------------------------------------------------------- the control room

## The long desk below the window. It is one board, so it has no gap. The person sits at -Z.
static func counter(b: WorldBatch) -> void:
	var size: Vector3 = HallLayout.DESK
	var base: Transform3D = Transform3D(Basis.IDENTITY, HallLayout.DESK_AT)
	b.box(Vector3(size.x, 0.034, size.z), WorldMats.scan("plywood", "1k", 1.1, Color(0.7, 0.52, 0.36)), Vector3(0.0, size.y - 0.017, 0.0), 0.004, Vector3.ZERO, base)
	b.box(Vector3(size.x + 0.002, 0.024, size.z + 0.002), WorldMats.paint(Color(0.07, 0.06, 0.055), 0.5), Vector3(0.0, size.y - 0.018, 0.0), 0.003, Vector3.ZERO, base)
	for x: float in [-size.x / 2.0 + 0.08, 0.42, size.x / 2.0 - 0.08]:
		for z: float in [-size.z / 2.0 + 0.06, size.z / 2.0 - 0.06]:
			b.box(Vector3(0.045, size.y - 0.034, 0.045), WorldProps.frame_steel(), Vector3(x, (size.y - 0.034) / 2.0, z), 0.004, Vector3.ZERO, base)
		b.box(Vector3(0.03, 0.045, size.z - 0.14), WorldProps.frame_steel(), Vector3(x, size.y - 0.06, 0.0), 0.004, Vector3.ZERO, base)
	b.box(Vector3(size.x - 0.2, 0.045, 0.03), WorldProps.frame_steel(), Vector3(0.0, size.y - 0.06, size.z / 2.0 - 0.06), 0.004, Vector3.ZERO, base)
	# The box with three drawers at the right hand of the person.
	var gray: StandardMaterial3D = WorldMats.paint(Color(0.38, 0.39, 0.38), 0.45, 0.2, 5.0, 0.09, 9.0)
	var at: Transform3D = base * WorldBatch.place(Vector3(-1.05, 0.0, -0.05), Vector3(0.0, 180.0, 0.0))
	b.box(Vector3(0.42, 0.6, 0.52), gray, Vector3(0.0, 0.36, 0.0), 0.005, Vector3.ZERO, at)
	b.box(Vector3(0.38, 0.06, 0.48), OfficeProps.black(), Vector3(0.0, 0.03, 0.0), 0.002, Vector3.ZERO, at)
	for drawer: int in 3:
		var y: float = 0.17 + float(drawer) * 0.19
		var out: float = 0.026 if drawer == 2 else 0.0
		b.box(Vector3(0.406, 0.182, 0.016), gray, Vector3(0.0, y, 0.264 + out), 0.004, Vector3.ZERO, at)
		b.box(Vector3(0.115, 0.007, 0.012), OfficeProps.chrome(), Vector3(0.0, y + 0.05, 0.277 + out), 0.002, Vector3.ZERO, at)
	OfficeProps.sheet(b, Vector2(0.4, 0.3), OfficeProps.mark("scuffs"), base * OfficeProps.lies(Vector3(-0.1, size.y + 0.0008, -0.2), 20.0))
	OfficeProps.sheet(b, Vector2(0.5, 0.4), OfficeProps.mark("scuffs"), base * OfficeProps.lies(Vector3(0.75, size.y + 0.0008, -0.1), 140.0))


## A box of white foam for fish, with its lid beside it or on it.
static func fish_box(b: WorldBatch, base: Transform3D, is_open: bool) -> void:
	var size: Vector3 = Vector3(0.56, 0.24, 0.36)
	var wall: float = 0.028
	b.box(Vector3(size.x, wall, size.z), foam(), Vector3(0.0, wall / 2.0, 0.0), 0.006, Vector3.ZERO, base)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(size.x, size.y, wall), foam(), Vector3(0.0, size.y / 2.0, side * (size.z - wall) / 2.0), 0.008, Vector3.ZERO, base)
		b.box(Vector3(wall, size.y, size.z), foam(), Vector3(side * (size.x - wall) / 2.0, size.y / 2.0, 0.0), 0.008, Vector3.ZERO, base)
	if is_open:
		b.box(Vector3(size.x, 0.03, size.z), foam(), Vector3(0.05, 0.2, -size.z / 2.0 - 0.06), 0.008, Vector3(74.0, 0.0, 2.0), base)
	else:
		b.box(Vector3(size.x + 0.006, 0.034, size.z + 0.006), foam(), Vector3(0.0, size.y + 0.016, 0.0), 0.01, Vector3(0.0, 1.0, 0.0), base)


## A sheet of paper on a wall with a strip of tape at its top. `at` is its middle, and it looks to +Z.
static func note(b: WorldBatch, at: Transform3D, size: Vector2) -> void:
	b.add(WorldProps.paper_sheet(size), OfficeProps.paper(), at)
	OfficeProps.sheet(b, Vector2(0.07, 0.022), WorldMats.masking_tape(), at * WorldBatch.place(Vector3(0.0, size.y / 2.0 - 0.002, 0.0012), Vector3(0.0, 0.0, size.x * 11.0)))
