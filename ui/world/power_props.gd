class_name PowerProps
extends RefCounted
## The large things for the power of the hall that the game builds itself: the generator, and the pump and the
## pipes of the water cooling. All functions are static. `HallLayout` has the places. The materials are of the
## kinds that the garage uses.

## The two pipes of the water in front of the racks: the cold one and the warm one, and their middle above the floor.
const PIPE: float = 0.026
const PIPE_Y: float = 0.05
const PIPE_Z: Array[float] = [2.06, 2.14]
## The pipes that go up to the cooler outside. They are beside the last rack, and not above one.
const RISER_X: Array[float] = [1.35, 1.43]
const RISER_Z: float = 0.055
## The place of the leak: a joint between two racks.
const LEAK: Vector3 = Vector3(-0.35, 0.0, 2.36)


# ------------------------------------------------------------------- the materials

static func shell() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.56, 0.37, 0.05), 0.5, 0.1, 5.0, 0.09, 7.0)


## The paint of the cold pipe (0) and of the warm pipe (1).
static func pipe_paint(index: int) -> StandardMaterial3D:
	return WorldMats.paint([Color(0.05, 0.16, 0.34), Color(0.38, 0.06, 0.035)][index], 0.42, 0.1, 5.0, 0.06, 6.0)


static func brass() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.62, 0.5, 0.26), 0.36, 0.75, 8.0, 0.08, Vector3(3.0, 26.0, 1.0))


# ------------------------------------------------------------------- the generator

## The generator in its box. Its short side with the panel looks to +Z. `lit` is the lamp of the panel, and
## `glass` is its display.
static func generator(b: WorldBatch, lit: Material, glass: Material) -> void:
	var box: AABB = HallLayout.GENERATOR
	var size: Vector3 = box.size
	var base: Transform3D = Transform3D(Basis.IDENTITY, Vector3(box.get_center().x, 0.0, box.get_center().z))
	var paint: StandardMaterial3D = shell()
	var black: StandardMaterial3D = OfficeProps.black()
	var hole: StandardMaterial3D = WorldMats.ink(Color(0.012, 0.013, 0.014))
	var front: float = size.z / 2.0
	var foot: float = 0.13
	# The frame at the floor, with the two pockets for a fork truck and four rubber feet.
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.06, 0.09, size.z), black, Vector3(side * (size.x / 2.0 - 0.03), 0.075, 0.0), 0.006, Vector3.ZERO, base)
		for z: float in [-0.24, 0.24]:
			b.box(Vector3(0.002, 0.05, 0.16), hole, Vector3(side * (size.x / 2.0 + 0.0006), 0.075, z), 0.0, Vector3.ZERO, base)
		for z: float in [-front + 0.09, front - 0.09]:
			b.rod(0.035, 0.03, black, Vector3(side * (size.x / 2.0 - 0.05), 0.015, z), Vector3.ZERO, 18, base)
	for z: float in [-front + 0.03, front - 0.03]:
		b.box(Vector3(size.x - 0.12, 0.07, 0.06), black, Vector3(0.0, 0.075, z), 0.005, Vector3.ZERO, base)
	# The shell, its roof, and the seam between the two.
	var high: float = size.y - foot
	b.box(Vector3(size.x - 0.03, high - 0.06, size.z - 0.03), paint, Vector3(0.0, foot + (high - 0.06) / 2.0, 0.0), 0.02, Vector3.ZERO, base)
	b.box(Vector3(size.x - 0.04, 0.012, size.z - 0.04), hole, Vector3(0.0, size.y - 0.062, 0.0), 0.0, Vector3.ZERO, base)
	b.box(Vector3(size.x, 0.055, size.z), paint, Vector3(0.0, size.y - 0.0275, 0.0), 0.018, Vector3.ZERO, base)
	# The eye for the crane, the cap of the fuel, and the short end of the silencer.
	b.add(OfficeProps.ring(0.032, 0.008, 24), OfficeProps.chrome(), base * WorldBatch.place(Vector3(0.0, size.y + 0.026, 0.0)))
	b.rod(0.038, 0.022, black, Vector3(0.18, size.y + 0.011, 0.38), Vector3.ZERO, 20, base)
	b.box(Vector3(0.05, 0.01, 0.012), black, Vector3(0.18, size.y + 0.026, 0.38), 0.003, Vector3(0.0, 30.0, 0.0), base)
	# The front: the air goes in behind the blades, and the panel is above them.
	var face: float = front - 0.015
	b.box(Vector3(0.46, 0.33, 0.004), hole, Vector3(0.0, 0.345, face), 0.0, Vector3.ZERO, base)
	var lean: float = deg_to_rad(28.0)
	b.add(WorldKit.box_row(Vector3(0.46, 0.0025, 0.036), 13, Vector3(0.0, cos(lean), -sin(lean)) * 0.0275), paint,
			base * Transform3D(Basis(Vector3.RIGHT, lean), Vector3(0.0, 0.195, face + 0.008)))
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.018, 0.36, 0.018), paint, Vector3(side * 0.235, 0.345, face + 0.006), 0.003, Vector3.ZERO, base)
	b.box(Vector3(0.44, 0.22, 0.014), OfficeProps.steel_dark(), Vector3(0.0, 0.69, face + 0.005), 0.006, Vector3.ZERO, base)
	b.box(Vector3(0.15, 0.075, 0.006), black, Vector3(-0.12, 0.725, face + 0.014), 0.003, Vector3.ZERO, base)
	b.box(Vector3(0.128, 0.053, 0.002), glass, Vector3(-0.12, 0.725, face + 0.018), 0.001, Vector3.ZERO, base)
	b.rod(0.009, 0.008, lit, Vector3(0.0, 0.745, face + 0.015), Vector3(90.0, 0.0, 0.0), 14, base)
	for key: int in 4:
		b.rod(0.0085, 0.008, OfficeProps.chrome(), Vector3(-0.175 + 0.037 * float(key), 0.65, face + 0.015), Vector3(90.0, 0.0, 0.0), 12, base)
	# The red button that stops it, on its yellow plate, and the key.
	b.rod(0.036, 0.004, WorldMats.ink(Color(0.72, 0.52, 0.04)), Vector3(0.13, 0.71, face + 0.014), Vector3(90.0, 0.0, 0.0), 24, base)
	b.rod(0.012, 0.022, black, Vector3(0.13, 0.71, face + 0.024), Vector3(90.0, 0.0, 0.0), 14, base)
	b.rod(0.024, 0.014, WorldMats.paint(Color(0.5, 0.02, 0.015), 0.35, 0.0, 6.0, 0.05, 6.0), Vector3(0.13, 0.71, face + 0.036), Vector3(90.0, 0.0, 0.0), 22, base)
	b.rod(0.012, 0.01, OfficeProps.chrome(), Vector3(0.03, 0.65, face + 0.015), Vector3(90.0, 0.0, 0.0), 14, base)
	# The two doors of the side that the player sees, with their hinges and latches.
	var wall: float = -size.x / 2.0 + 0.015
	for door: float in [-0.3, 0.3]:
		b.box(Vector3(0.008, 0.62, 0.56), paint, Vector3(wall - 0.003, 0.5, door), 0.004, Vector3.ZERO, base)
		b.box(Vector3(0.012, 0.09, 0.03), black, Vector3(wall - 0.009, 0.5, door + signf(-door) * 0.235), 0.003, Vector3.ZERO, base)
		for y: float in [0.27, 0.73]:
			b.rod(0.008, 0.06, OfficeProps.chrome(), Vector3(wall - 0.008, y, door + signf(door) * 0.283), Vector3.ZERO, 10, base)
		b.add(WorldKit.box_row(Vector3(0.006, 0.006, 0.34), 7, Vector3(0.0, 0.022, 0.0)), hole, base * WorldBatch.place(Vector3(wall - 0.0055, 0.24, door)))
	_generator_pipes(b, box)


## The exhaust goes along the back wall and out at the side. The cable goes up to the breaker box.
static func _generator_pipes(b: WorldBatch, box: AABB) -> void:
	var out: float = HallLayout.ROOM.end.x
	var y: float = 0.56
	b.add(WorldKit.tube(PackedVector3Array([
		Vector3(box.end.x - 0.03, y, 0.2), Vector3(box.end.x + 0.1, y, 0.2), Vector3(box.end.x + 0.3, y + 0.02, 0.17), Vector3(out - 0.1, y + 0.03, 0.17), Vector3(out, y + 0.03, 0.17),
	]), 0.036, 14, 0.014, 0.07), OfficeProps.zinc())
	b.rod(0.06, 0.012, OfficeProps.zinc(), Vector3(out - 0.006, y + 0.03, 0.17), Vector3(0.0, 0.0, 90.0), 22)
	b.rod(0.05, 0.02, OfficeProps.zinc(), Vector3(box.end.x - 0.008, y, 0.2), Vector3(0.0, 0.0, 90.0), 20)
	var up: float = HallLayout.BREAKER.position.x + 0.1
	b.add(WorldKit.tube(PackedVector3Array([
		Vector3(box.end.x - 0.02, 0.3, 0.16), Vector3(box.end.x + 0.12, 0.27, 0.14), Vector3(up - 0.08, 0.3, 0.09), Vector3(up, 0.42, 0.075), Vector3(up, 0.9, 0.075), Vector3(up, HallLayout.BREAKER.position.y + 0.01, 0.06),
	]), 0.017, 12, 0.03), OfficeProps.black())


# ------------------------------------------------------------------- the water cooling

## The pump with its tank: it stands beside the last place for a rack. `lit` is its lamp.
static func pump(b: WorldBatch, lit: Material) -> void:
	var box: AABB = HallLayout.PUMP
	var size: Vector3 = box.size
	var base: Transform3D = Transform3D(Basis.IDENTITY, Vector3(box.get_center().x, 0.0, box.get_center().z))
	var steel: StandardMaterial3D = WorldProps.frame_steel()
	# An open frame, so the pump and the tank show.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box(Vector3(0.03, size.y - 0.02, 0.03), steel, Vector3(x * (size.x / 2.0 - 0.015), size.y / 2.0 + 0.01, z * (size.z / 2.0 - 0.015)), 0.003, Vector3.ZERO, base)
			b.rod(0.022, 0.02, OfficeProps.black(), Vector3(x * (size.x / 2.0 - 0.015), 0.01, z * (size.z / 2.0 - 0.015)), Vector3.ZERO, 14, base)
		for y: float in [0.05, size.y - 0.015]:
			b.box(Vector3(0.03, 0.03, size.z - 0.06), steel, Vector3(x * (size.x / 2.0 - 0.015), y, 0.0), 0.003, Vector3.ZERO, base)
	for z: float in [-1.0, 1.0]:
		for y: float in [0.05, size.y - 0.015]:
			b.box(Vector3(size.x - 0.06, 0.03, 0.03), steel, Vector3(0.0, y, z * (size.z / 2.0 - 0.015)), 0.003, Vector3.ZERO, base)
	b.box(Vector3(size.x - 0.03, 0.006, size.z - 0.03), OfficeProps.zinc(), Vector3(0.0, 0.068, 0.0), 0.001, Vector3.ZERO, base)
	# The tank for the water that gets warm, at the back.
	b.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.06, 0.004), Vector2(0.1, 0.03), Vector2(0.112, 0.07), Vector2(0.112, 0.4), Vector2(0.1, 0.44), Vector2(0.06, 0.466), Vector2(0.0, 0.47),
	]), 32), pipe_paint(1), base * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -0.09)))
	for y: float in [0.5, 0.8]:
		b.add(OfficeProps.ring(0.114, 0.006, 32), OfficeProps.zinc(), base * WorldBatch.place(Vector3(0.0, y, -0.09), Vector3(90.0, 0.0, 0.0)))
	# The pump: a round body, and a motor with the fins that keep it cool.
	var gray: StandardMaterial3D = WorldMats.paint(Color(0.07, 0.17, 0.19), 0.45, 0.2, 5.0, 0.08, 8.0)
	b.rod(0.078, 0.07, gray, Vector3(-0.075, 0.18, 0.09), Vector3(0.0, 0.0, 90.0), 28, base)
	b.rod(0.052, 0.17, gray, Vector3(0.045, 0.18, 0.09), Vector3(0.0, 0.0, 90.0), 24, base)
	for turn: int in 10:
		b.box(Vector3(0.15, 0.012, 0.004), gray, Vector3(0.045, 0.18, 0.09) + Vector3(0.0, cos(TAU * float(turn) / 10.0), sin(TAU * float(turn) / 10.0)) * 0.056, 0.0, Vector3(36.0 * float(turn), 0.0, 0.0), base)
	b.box(Vector3(0.07, 0.03, 0.05), OfficeProps.black(), Vector3(0.045, 0.247, 0.09), 0.004, Vector3.ZERO, base)
	b.box(Vector3(0.2, 0.03, 0.1), steel, Vector3(0.0, 0.086, 0.09), 0.003, Vector3.ZERO, base)
	# Two valves with red wheels, and two dials that show the pressure.
	for index: int in 2:
		var x: float = -0.085 + 0.17 * float(index)
		var at: Vector3 = Vector3(x, 0.0, size.z / 2.0 - 0.07)
		b.add(WorldKit.tube(PackedVector3Array([
			base * Vector3(x, 0.24 + 0.25 * float(index), 0.05), base * Vector3(x, 0.3 + 0.2 * float(index), at.z - 0.03), base * Vector3(x, 0.44, at.z), base * Vector3(x, 0.2, at.z), base * Vector3(x, 0.09, at.z + 0.01),
			Vector3(base.origin.x + x, PIPE_Y, PIPE_Z[0] - 0.24), Vector3(base.origin.x + x, PIPE_Y, PIPE_Z[index]),
		]), PIPE - 0.004, 12, 0.02), pipe_paint(index))
		b.rod(0.034, 0.05, brass(), at + Vector3(0.0, 0.33, 0.0), Vector3.ZERO, 6, base)
		b.rod(0.007, 0.05, OfficeProps.chrome(), at + Vector3(0.0, 0.33, 0.045), Vector3(90.0, 0.0, 0.0), 10, base)
		var red: StandardMaterial3D = WorldMats.paint(Color(0.42, 0.025, 0.02), 0.3, 0.0, 6.0, 0.06, 6.0)
		b.add(OfficeProps.ring(0.034, 0.0055, 24), red, base * WorldBatch.place(at + Vector3(0.0, 0.33, 0.068)))
		for bar: int in 2:
			b.box(Vector3(0.066, 0.007, 0.005), red, at + Vector3(0.0, 0.33, 0.068), 0.0, Vector3(0.0, 0.0, 45.0 + 90.0 * float(bar)), base)
		var dial: Vector3 = at + Vector3(0.0, 0.52, 0.03)
		b.rod(0.036, 0.026, OfficeProps.chrome(), dial, Vector3(90.0, 0.0, 0.0), 26, base)
		b.rod(0.031, 0.002, OfficeProps.paper(), dial + Vector3(0.0, 0.0, 0.0135), Vector3(90.0, 0.0, 0.0), 26, base)
		b.box(Vector3(0.003, 0.026, 0.001), WorldMats.ink(Color(0.4, 0.02, 0.02)), dial + Vector3(0.005 - 0.012 * float(index), 0.007, 0.0152), 0.0, Vector3(0.0, 0.0, -40.0 + 62.0 * float(index)), base)
		b.rod(0.008, 0.07, brass(), dial - Vector3(0.0, 0.06, 0.0), Vector3.ZERO, 10, base)
	# The box of its switch.
	b.box(Vector3(0.2, 0.14, 0.07), WorldMats.paint(Color(0.4, 0.42, 0.42), 0.5, 0.0, 5.0, 0.05, 6.0), Vector3(0.0, size.y - 0.12, size.z / 2.0 - 0.036), 0.006, Vector3.ZERO, base)
	b.rod(0.01, 0.008, lit, Vector3(-0.06, size.y - 0.1, size.z / 2.0 + 0.002), Vector3(90.0, 0.0, 0.0), 14, base)
	b.rod(0.018, 0.012, OfficeProps.black(), Vector3(0.05, size.y - 0.12, size.z / 2.0 + 0.004), Vector3(90.0, 0.0, 0.0), 18, base)
	b.box(Vector3(0.007, 0.032, 0.012), OfficeProps.black(), Vector3(0.05, size.y - 0.12, size.z / 2.0 + 0.012), 0.002, Vector3(0.0, 0.0, -35.0), base)
	_risers(b, box)


## Two pipes with foam go from the pump to the back wall, and up through the ceiling to the cooler outside.
static func _risers(b: WorldBatch, box: AABB) -> void:
	var top: float = HallLayout.ROOM.end.y
	for index: int in 2:
		var x: float = RISER_X[index]
		var y: float = 0.62 + 0.1 * float(index)
		b.add(WorldKit.tube(PackedVector3Array([
			Vector3(x + 0.05, y, box.position.z + 0.08), Vector3(x + 0.03, y, box.position.z - 0.06), Vector3(x, y, 0.4), Vector3(x, y + 0.03, 0.13), Vector3(x, y + 0.14, RISER_Z), Vector3(x, 2.0, RISER_Z), Vector3(x, top + 0.02, RISER_Z),
		]), 0.029, 12, 0.04), HallProps.insulation())
		b.rod(0.05, 0.012, OfficeProps.zinc(), Vector3(x, top - 0.006, RISER_Z), Vector3.ZERO, 20)
		for clip: float in [1.3, 2.2, 3.1]:
			b.rod(0.032, 0.022, OfficeProps.zinc(), Vector3(x, clip, RISER_Z), Vector3.ZERO, 16)
		# A band of color tells which pipe it is.
		for band: float in [1.75, 2.65]:
			b.rod(0.0305, 0.06, pipe_paint(index), Vector3(x, band, RISER_Z), Vector3.ZERO, 16)
	for clip: float in [1.3, 2.2, 3.1]:
		b.box(Vector3(0.16, 0.03, 0.024), OfficeProps.zinc(), Vector3((RISER_X[0] + RISER_X[1]) / 2.0, clip, 0.012), 0.003)


## The two pipes on the floor in front of this many racks, with a hose from each one into each rack.
static func floor_pipes(b: WorldBatch, racks: int) -> void:
	var box: AABB = HallLayout.PUMP
	var from: float = HallLayout.rack_x(0) - 0.24
	for index: int in 2:
		var to: float = box.get_center().x - 0.085 + 0.17 * float(index) + PIPE
		var z: float = PIPE_Z[index]
		var paint: StandardMaterial3D = pipe_paint(index)
		b.rod(PIPE, to - from, paint, Vector3((from + to) / 2.0, PIPE_Y, z), Vector3(0.0, 0.0, 90.0), 14)
		for end: float in [from, to]:
			b.rod(PIPE + 0.006, 0.02, brass(), Vector3(end, PIPE_Y, z), Vector3(0.0, 0.0, 90.0), 6)
		for rack: int in HallLayout.RACKS:
			var joint: float = HallLayout.rack_x(rack) + HallLayout.RACK_STEP / 2.0
			b.rod(PIPE + 0.007, 0.05, OfficeProps.zinc(), Vector3(joint, PIPE_Y, z), Vector3(0.0, 0.0, 90.0), 16)
			for bolt: float in [-0.028, 0.028]:
				b.rod(PIPE + 0.012, 0.008, OfficeProps.zinc(), Vector3(joint + bolt, PIPE_Y, z), Vector3(0.0, 0.0, 90.0), 16)
		for rack: int in racks:
			var x: float = HallLayout.rack_x(rack) - 0.06 + 0.12 * float(index)
			b.rod(0.017, 0.045, brass(), Vector3(x, PIPE_Y + PIPE + 0.012, z), Vector3.ZERO, 12)
			b.add(WorldKit.tube(PackedVector3Array([
				Vector3(x, PIPE_Y + PIPE + 0.03, z), Vector3(x, PIPE_Y + PIPE + 0.07, z - 0.02), Vector3(x, PIPE_Y + PIPE + 0.075, z - 0.07), Vector3(x, 0.12, HallLayout.RACK_FRONT - 0.02), Vector3(x, 0.115, HallLayout.RACK_FRONT - 0.14),
			]), 0.012, 9, 0.012), OfficeProps.black())
	# The feet that hold both pipes.
	var middle: float = (PIPE_Z[0] + PIPE_Z[1]) / 2.0
	for rack: int in HallLayout.RACKS:
		var x: float = HallLayout.rack_x(rack) + 0.18
		b.box(Vector3(0.03, PIPE_Y - PIPE, 0.17), OfficeProps.zinc(), Vector3(x, (PIPE_Y - PIPE) / 2.0, middle), 0.002)
		for z: float in PIPE_Z:
			b.rod(PIPE + 0.003, 0.02, OfficeProps.zinc(), Vector3(x, PIPE_Y, z), Vector3(0.0, 0.0, 90.0), 14)


## A leak: the water on the floor, and the bucket that does not catch it.
static func leak(b: WorldBatch) -> void:
	var water: StandardMaterial3D = WorldMats.glass(Color(0.05, 0.075, 0.085), 0.72, 0.04)
	b.add(_puddle(), water, WorldBatch.place(LEAK + Vector3(0.0, 0.002, 0.05)))
	var zinc: StandardMaterial3D = OfficeProps.zinc()
	var at: Vector3 = LEAK + Vector3(0.42, 0.0, 0.1)
	b.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.004), Vector2(0.095, 0.004), Vector2(0.098, 0.0), Vector2(0.13, 0.25), Vector2(0.136, 0.252), Vector2(0.136, 0.26), Vector2(0.126, 0.26), Vector2(0.094, 0.012), Vector2(0.0, 0.012),
	]), 32), zinc, Transform3D(Basis.IDENTITY, at))
	b.add(WorldKit.tube(PackedVector3Array([
		at + Vector3(-0.134, 0.23, 0.0), at + Vector3(-0.1, 0.225, 0.1), at + Vector3(0.0, 0.215, 0.146), at + Vector3(0.1, 0.225, 0.1), at + Vector3(0.134, 0.23, 0.0),
	]), 0.004, 8, 0.02), zinc)


## One flat pool with an uneven edge. Parts that overlap would show, because the water is clear.
static func _puddle() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var edge: PackedVector3Array = []
	for step: int in 64:
		var turn: float = TAU * float(step) / 64.0
		var wide: float = 1.0 + 0.13 * sin(turn * 3.0 + 0.7) + 0.08 * sin(turn * 5.0 + 2.1) + 0.04 * sin(turn * 9.0)
		edge.append(Vector3(cos(turn) * 0.52, 0.0, sin(turn) * 0.24) * wide)
	for step: int in 64:
		for point: Vector3 in [Vector3.ZERO, edge[step], edge[(step + 1) % 64]]:
			tool.set_uv(Vector2(point.x, point.z))
			tool.add_vertex(point)
	tool.generate_tangents()
	return tool.commit()
