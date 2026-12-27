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


## The steel plate, the round foot, and the wooden rail of a wall. `rail` is false where a rail is in the way.
static func wall_foot(b: WorldBatch, base: Transform3D, long: float, rail: bool) -> void:
	var band: float = HallLayout.BAND
	b.box(Vector3(long, band, 0.004), kick_steel(), Vector3(long / 2.0, band / 2.0, 0.002), 0.0, Vector3.ZERO, base)
	b.box(Vector3(long, 0.012, 0.007), OfficeProps.zinc(), Vector3(long / 2.0, band, 0.0035), 0.002, Vector3.ZERO, base)
	b.box(Vector3(long, 0.1, 0.05), WorldMats.paint(Color(0.27, 0.29, 0.3), 0.7), Vector3(long / 2.0, 0.035, 0.012), 0.02, Vector3.ZERO, base)
	for index: int in int(long / 0.575):
		for y: float in [0.13, band - 0.04]:
			b.rod(0.006, 0.003, OfficeProps.chrome(), Vector3(0.28 + float(index) * 0.575, y, 0.005), Vector3(90.0, 0.0, 0.0), 8, base)
	if rail:
		b.box(Vector3(long, 0.16, 0.045), WorldMats.scan("wood_table_worn", "1k", 0.6, Color(0.7, 0.66, 0.6)), Vector3(long / 2.0, 0.86, 0.055), 0.008, Vector3.ZERO, base)
		for index: int in int(long / PANEL):
			b.box(Vector3(0.06, 0.12, 0.034), OfficeProps.zinc(), Vector3(0.575 + float(index) * PANEL, 0.86, 0.017), 0.002, Vector3.ZERO, base)
			b.rod(0.011, 0.006, OfficeProps.chrome(), Vector3(0.575 + float(index) * PANEL, 0.86, 0.079), Vector3(90.0, 0.0, 0.0), 10, base)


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

# ------------------------------------------------------------------- the work place

# ------------------------------------------------------------------- the control room
