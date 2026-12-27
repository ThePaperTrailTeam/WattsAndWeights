class_name PowerProps
extends RefCounted
## The large things for the power of the hall that the game builds itself. All functions are static.
## `HallLayout` has the places. The materials are of the kinds that the garage uses.


# ------------------------------------------------------------------- the materials

static func shell() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.56, 0.37, 0.05), 0.5, 0.1, 5.0, 0.09, 7.0)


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
