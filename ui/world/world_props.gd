class_name WorldProps
extends RefCounted
## The things of the garage that the game builds itself: the monitor, the keyboard, the
## mouse, the mug, the rack, the workbench, the lights, and the equipment. All functions
## are static. Each thing goes into a batch at a place, and it stands on Y = 0 there.

static func beige() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.5, 0.48, 0.41), 0.5, 0.0, 6.0, 0.08, 3.0, 0.5)


static func beige_dark() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.34, 0.33, 0.29), 0.5, 0.0, 6.0, 0.08, 3.0, 0.5)


static func frame_steel() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.16, 0.19, 0.22), 0.5, 0.7, 6.0, 0.15, 5.0, 0.8)


static func white_enamel() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.7, 0.69, 0.63), 0.32, 0.0, 6.0, 0.06, 3.0, 0.6)


static func dark() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.03, 0.03, 0.034), 0.5, 0.0, 20.0, 0.2, 30.0)


## A tube monitor from about the year 2000. Its foot is at the origin, and its glass looks
## to +Z. `GarageLayout.GLASS_AT` is the middle of the glass.
static func monitor(batch: WorldBatch, base: Transform3D, lamp: Material) -> void:
	var up: Transform3D = base * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.262, 0.0))
	batch.add(WorldKit.loft([
		Vector3(0.2, 0.19, -0.21), Vector3(0.31, 0.29, -0.13), Vector3(0.395, 0.365, 0.0), Vector3(0.41, 0.385, 0.14),
		Vector3(0.41, 0.385, 0.188), Vector3(0.398, 0.373, 0.2),
	] as Array[Vector3], PackedFloat32Array([0.05, 0.06, 0.035, 0.02, 0.018, 0.014]),
			PackedVector2Array([Vector2(0.0, 0.012), Vector2(0.0, 0.006)])), WorldMats.old_plastic(), up)
	# The inner frame, the glass, and the row of small buttons.
	# Its front is behind the glass, so that the glass shows from each side.
	batch.box(Vector3(0.349, 0.269, 0.006), WorldMats.old_plastic(0.82), Vector3(0.0, 0.01, 0.1972), 0.002, Vector3.ZERO, up)
	# The seam where the front part of the case meets the back part: a thin dark line near the edge.
	var seam: StandardMaterial3D = WorldMats.paint(Color(0.16, 0.13, 0.09), 0.8)
	for side: float in [-1.0, 1.0]:
		batch.box(Vector3(0.0011, 0.349, 0.0006), seam, Vector3(side * 0.1876, 0.0, 0.2), 0.0002, Vector3.ZERO, up)
		batch.box(Vector3(0.375, 0.0011, 0.0006), seam, Vector3(0.0, side * 0.175, 0.2), 0.0002, Vector3.ZERO, up)
	# At the right of the glass: slits for a small speaker, and a button with its ring.
	for slit: int in 6:
		batch.box(Vector3(0.0085, 0.0011, 0.0006), seam, Vector3(0.1808, -0.012 - float(slit) * 0.0042, 0.2), 0.0003, Vector3.ZERO, up)
	batch.rod(0.0048, 0.0012, WorldMats.old_plastic(0.6), Vector3(0.1808, -0.062, 0.2), Vector3(90.0, 0.0, 0.0), 16, up)
	batch.rod(0.0036, 0.0022, WorldMats.old_plastic(0.86), Vector3(0.1808, -0.062, 0.2004), Vector3(90.0, 0.0, 0.0), 16, up)
	# Dust in the corners of the inner frame, where no cloth comes.
	var corner: QuadMesh = QuadMesh.new()
	corner.size = Vector2(0.05, 0.05)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			# The sheet has its dust at the top left. A turn puts the dust into each corner.
			var turned: Basis = Basis.from_scale(Vector3(-x, y, 1.0))
			batch.add(corner, WorldMats.corner_dust(), up * Transform3D(turned, Vector3(x * (0.1745 - 0.025), 0.01 + y * (0.1345 - 0.025), 0.2006)))
	# The glass is flat, so that the picture of the system sits on it with no error.
	batch.add(WorldKit.round_sheet(GarageLayout.GLASS, 0.0), WorldMats.screen_glass(),
			base * Transform3D(Basis.IDENTITY, GarageLayout.GLASS_AT))
	for button: int in 4:
		batch.rod(0.005, 0.004, beige_dark(), Vector3(-0.02 + float(button) * 0.02, -0.158, 0.2), Vector3(90.0, 0.0, 0.0), 10, up)
	batch.rod(0.009, 0.004, beige_dark(), Vector3(0.15, -0.158, 0.2), Vector3(90.0, 0.0, 0.0), 14, up)
	batch.box(Vector3(0.006, 0.003, 0.002), lamp, Vector3(0.128, -0.158, 0.2), 0.0005, Vector3.ZERO, up)
	# The slits for the air, on the top and on the sides.
	var slits: StandardMaterial3D = WorldMats.holes(Color(0.3, 0.28, 0.22), 0.007, 0.6, 0.0)
	batch.box(Vector3(0.24, 0.002, 0.1), slits, Vector3(0.0, 0.181, 0.03), 0.0005, Vector3(-5.0, 0.0, 0.0), up)
	# The foot turns and tilts. The monitor leans back a little.
	batch.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.135, 0.008), Vector2(0.12, 0.02), Vector2(0.075, 0.03),
		Vector2(0.065, 0.075), Vector2(0.0, 0.075),
	]), 28), beige(), base)
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(0.05, 0.2, -0.2), Vector3(0.07, 0.1, -0.26), Vector3(0.1, 0.012, -0.24), Vector3(0.3, 0.008, -0.2),
	]), 0.004, 6, 0.02), dark(), base)


## The sticky note on the frame of the monitor: a paper with a soft bend, a strip of old
## tape that holds its top edge, and its shadow on the frame. `base` is the place of the
## monitor. The text of the note is not here: the room draws it above the picture.
static func sticky_note(batch: WorldBatch, base: Transform3D) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: int = 10
	var rows: int = 16
	for row: int in rows:
		for column: int in columns:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u: float = float(column + corner.x) / float(columns)
				var v: float = float(row + corner.y) / float(rows)
				var along: Vector3 = GarageLayout.note_local(u + 0.01, v) - GarageLayout.note_local(u - 0.01, v)
				var down: Vector3 = GarageLayout.note_local(u, v + 0.01) - GarageLayout.note_local(u, v - 0.01)
				st.set_normal(down.cross(along).normalized())
				st.set_uv(Vector2(u, v))
				st.add_vertex(GarageLayout.note_local(u, v))
	st.generate_tangents()
	batch.add(st.commit(), WorldMats.note_paper(), base)
	# The tape: half on the paper and half on the plastic, and not exactly level.
	var tape: Vector2 = GarageLayout.NOTE_TAPE
	var middle: Vector3 = GarageLayout.note_local(0.34, 0.0) + Vector3(0.0, 0.001, 0.0005)
	var strip: QuadMesh = QuadMesh.new()
	strip.size = tape
	batch.add(strip, WorldMats.masking_tape(), base * WorldBatch.place(middle, Vector3(0.0, 0.0, -4.0)))
	# The shadow on the frame: thin at the tape, and wide below the edge that lifts. It
	# ends at the edge of the monitor, because the rest of the paper hangs over the wall.
	var top_left: Vector3 = GarageLayout.note_local(0.0, 0.0)
	var low_right: Vector3 = GarageLayout.note_local(1.0, 1.0)
	var monitor_edge: float = 0.196
	var shade_wide: float = monitor_edge - top_left.x + 0.006
	var shade_high: float = top_left.y - low_right.y + 0.02
	var shade: QuadMesh = QuadMesh.new()
	shade.size = Vector2(shade_wide, shade_high)
	var shade_at: Vector3 = Vector3(top_left.x - 0.006 + shade_wide / 2.0, top_left.y + 0.002 - shade_high / 2.0, GarageLayout.GLASS_AT.z - 0.0008)
	batch.add(shade, WorldMats.contact_shadow(), base * Transform3D(Basis.IDENTITY, shade_at))


## A keyboard with two colors of keys. Some keys sit a little crooked.
## `is_loud` gives the loud keyboard of the shop: a dark and high one, with keys in three colors.
static func keyboard(batch: WorldBatch, base: Transform3D, is_loud: bool = false) -> void:
	var body: StandardMaterial3D = WorldMats.paint(Color(0.07, 0.07, 0.08), 0.5, 0.2, 6.0, 0.1, 6.0, 0.4) if is_loud else beige()
	var key_a: StandardMaterial3D = WorldMats.paint(Color(0.8, 0.78, 0.7), 0.6, 0.0, 6.0, 0.1, 6.0) if is_loud else beige()
	var key_b: StandardMaterial3D = WorldMats.paint(Color(0.75, 0.22, 0.15), 0.6, 0.0, 6.0, 0.1, 6.0) if is_loud else beige_dark()
	var high: float = 0.012 if is_loud else 0.0
	batch.box(Vector3(0.45, 0.022 + high, 0.165), body, Vector3(0.0, 0.013 + high / 2.0, 0.0), 0.005, Vector3(5.0, 0.0, 0.0), base)
	batch.box(Vector3(0.45, 0.014 + high, 0.03), body, Vector3(0.0, 0.016 + high / 2.0, -0.07), 0.004, Vector3.ZERO, base)
	for row: int in 5:
		for column: int in 21:
			if column == 15 or (column == 19 and row == 0):
				continue
			if row == 4 and column > 3 and column < 10 and column != 6:
				continue
			var is_dark: bool = column >= 16 or column == 0 or (row == 4 and column != 6) or (row == 0 and column % 5 == 0)
			var size: Vector3 = Vector3(0.0162, 0.009 + high * 0.5, 0.0162)
			if row == 4 and column == 6:
				size.x = 0.11
			var lean: float = (GaragePlan.chance(row * 31 + column, 5) - 0.5) * 5.0
			batch.box(size, key_b if is_dark else key_a,
					Vector3(-0.2 + float(column) * 0.0198 + (0.02 if row == 4 and column == 6 else 0.0),
					0.029 + high + float(4 - row) * 0.0022 + GaragePlan.chance(column, row) * 0.0008, -0.045 + float(row) * 0.0198),
					0.0025, Vector3(5.0 + lean, lean * 0.6, lean * 0.4), base)
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(-0.1, 0.02, -0.08), Vector3(-0.2, 0.004, -0.13), Vector3(-0.26, 0.004, -0.2), Vector3(-0.2, 0.004, -0.34),
	]), 0.0025, 5, 0.02), beige_dark(), base)


## A plant in a pot of clay: long leaves that stand up and lean out.
static func plant(batch: WorldBatch, base: Transform3D) -> void:
	var clay: StandardMaterial3D = WorldMats.paint(Color(0.6, 0.32, 0.2), 0.85, 0.0, 8.0, 0.4, 8.0, 0.5)
	batch.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.055, 0.0), Vector2(0.075, 0.1), Vector2(0.082, 0.1), Vector2(0.082, 0.118), Vector2(0.066, 0.118),
		Vector2(0.062, 0.1), Vector2(0.0, 0.1),
	]), 20), clay, base)
	batch.rod(0.064, 0.006, WorldMats.paint(Color(0.1, 0.07, 0.05), 0.95, 0.0, 20.0, 0.8, 30.0), Vector3(0.0, 0.103, 0.0), Vector3.ZERO, 16, base)
	var green: StandardMaterial3D = WorldMats.paint(Color(0.14, 0.33, 0.13), 0.55, 0.0, 9.0, 0.3, 14.0, 0.3)
	var pale: StandardMaterial3D = WorldMats.paint(Color(0.3, 0.45, 0.16), 0.55, 0.0, 9.0, 0.3, 14.0, 0.3)
	for leaf: int in 9:
		var long: float = 0.2 + GaragePlan.chance(leaf, 3) * 0.16
		var mesh: ArrayMesh = WorldKit.loft([
			Vector3(0.022, 0.004, 0.0), Vector3(0.04, 0.004, long * 0.4), Vector3(0.03, 0.003, long * 0.8), Vector3(0.004, 0.002, long),
		] as Array[Vector3], PackedFloat32Array([0.002, 0.002, 0.0015, 0.001]))
		var lean: float = 8.0 + GaragePlan.chance(leaf, 7) * 22.0
		var around: float = float(leaf) * 137.5
		batch.add(mesh, pale if leaf % 3 == 0 else green,
				base * WorldBatch.place(Vector3(0.0, 0.1, 0.0), Vector3(0.0, around, 0.0)) * WorldBatch.place(Vector3(0.0, 0.0, 0.02 + float(leaf % 3) * 0.012), Vector3(-90.0 + lean, 0.0, 0.0)))


## A coffee machine: a dark body, a plate with a pot of glass, and a small light.
static func coffee_machine(batch: WorldBatch, base: Transform3D, lamp: Material) -> void:
	var body: StandardMaterial3D = WorldMats.paint(Color(0.09, 0.09, 0.1), 0.45, 0.1, 6.0, 0.15, 5.0, 0.5)
	batch.box(Vector3(0.2, 0.03, 0.27), body, Vector3(0.0, 0.015, 0.0), 0.008, Vector3.ZERO, base)
	batch.box(Vector3(0.2, 0.3, 0.1), body, Vector3(0.0, 0.18, -0.085), 0.012, Vector3.ZERO, base)
	batch.box(Vector3(0.2, 0.075, 0.25), body, Vector3(0.0, 0.3, -0.01), 0.014, Vector3.ZERO, base)
	batch.rod(0.068, 0.006, frame_steel(), Vector3(0.0, 0.033, 0.05), Vector3.ZERO, 20, base)
	# The pot has coffee in it.
	batch.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.064, 0.05), Vector2(0.058, 0.11), Vector2(0.045, 0.13), Vector2(0.0, 0.13),
	]), 20), WorldMats.paint(Color(0.1, 0.05, 0.025), 0.12, 0.0, 6.0, 0.05, 6.0), base * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.036, 0.05)))
	batch.box(Vector3(0.016, 0.08, 0.03), body, Vector3(0.07, 0.11, 0.07), 0.004, Vector3.ZERO, base)
	batch.box(Vector3(0.014, 0.008, 0.004), lamp, Vector3(0.06, 0.3, 0.117), 0.001, Vector3.ZERO, base)


## A chair for an office: a seat and a back with cloth, a column, and five legs with wheels.
static func chair(batch: WorldBatch, base: Transform3D) -> void:
	var cloth: StandardMaterial3D = WorldMats.paint(Color(0.1, 0.13, 0.2), 0.95, 0.0, 30.0, 0.6, 20.0, 0.4)
	batch.box(Vector3(0.46, 0.075, 0.44), cloth, Vector3(0.0, 0.47, 0.0), 0.03, Vector3.ZERO, base)
	batch.box(Vector3(0.42, 0.5, 0.065), cloth, Vector3(0.0, 0.8, -0.215), 0.03, Vector3(-9.0, 0.0, 0.0), base)
	batch.box(Vector3(0.05, 0.26, 0.02), dark(), Vector3(0.0, 0.58, -0.235), 0.004, Vector3(-9.0, 0.0, 0.0), base)
	batch.rod(0.027, 0.32, frame_steel(), Vector3(0.0, 0.27, 0.0), Vector3.ZERO, 14, base)
	batch.rod(0.045, 0.05, dark(), Vector3(0.0, 0.1, 0.0), Vector3.ZERO, 14, base)
	for leg: int in 5:
		var around: Transform3D = base * WorldBatch.place(Vector3.ZERO, Vector3(0.0, float(leg) * 72.0 + 20.0, 0.0))
		batch.box(Vector3(0.036, 0.028, 0.3), dark(), Vector3(0.0, 0.085, 0.15), 0.008, Vector3(6.0, 0.0, 0.0), around)
		batch.rod(0.026, 0.03, dark(), Vector3(0.0, 0.028, 0.29), Vector3(0.0, 0.0, 90.0), 12, around)
	for arm: float in [-0.25, 0.25]:
		batch.box(Vector3(0.03, 0.18, 0.03), dark(), Vector3(arm, 0.58, -0.02), 0.006, Vector3.ZERO, base)
		batch.box(Vector3(0.05, 0.025, 0.26), dark(), Vector3(arm, 0.68, 0.0), 0.01, Vector3.ZERO, base)


static func mouse(batch: WorldBatch, base: Transform3D) -> void:
	var sections: Array[Vector3] = [
		Vector3(0.04, 0.012, -0.055), Vector3(0.058, 0.03, -0.032), Vector3(0.062, 0.037, 0.008),
		Vector3(0.056, 0.03, 0.04), Vector3(0.04, 0.014, 0.056),
	]
	var lifts: PackedVector2Array = PackedVector2Array()
	for section: Vector3 in sections:
		lifts.append(Vector2(0.0, section.y / 2.0))
	batch.add(WorldKit.loft(sections, PackedFloat32Array([0.006, 0.014, 0.018, 0.014, 0.007]), lifts), beige(), base)
	batch.box(Vector3(0.0012, 0.003, 0.04), beige_dark(), Vector3(0.0, 0.0335, -0.03), 0.0003, Vector3(-14.0, 0.0, 0.0), base)
	batch.box(Vector3(0.05, 0.003, 0.0012), beige_dark(), Vector3(0.0, 0.0372, -0.008), 0.0003, Vector3.ZERO, base)
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(0.0, 0.01, -0.054), Vector3(0.02, 0.003, -0.12), Vector3(-0.04, 0.003, -0.2), Vector3(-0.03, 0.003, -0.32),
	]), 0.002, 5, 0.02), beige_dark(), base)


## An enamel mug with a dark rim. The enamel has two chips.
static func mug(batch: WorldBatch, base: Transform3D) -> void:
	batch.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.036, 0.0), Vector2(0.04, 0.004), Vector2(0.042, 0.086), Vector2(0.0405, 0.088),
		Vector2(0.0385, 0.012), Vector2(0.0, 0.009),
	]), 28), white_enamel(), base)
	var rim: StandardMaterial3D = WorldMats.paint(Color(0.04, 0.07, 0.16), 0.3, 0.0, 40.0, 0.1, 12.0)
	batch.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0423, 0.083), Vector2(0.0432, 0.089), Vector2(0.041, 0.0905), Vector2(0.0398, 0.087),
	]), 28), rim, base)
	batch.rod(0.0385, 0.001, WorldMats.paint(Color(0.05, 0.03, 0.02), 0.15), Vector3(0.0, 0.07, 0.0), Vector3.ZERO, 24, base)
	var points: PackedVector3Array = PackedVector3Array()
	for step: int in 9:
		var a: float = -PI / 2.0 + PI * float(step) / 8.0
		points.append(Vector3(-0.04 - cos(a) * 0.022, 0.046 + sin(a) * 0.026, 0.0))
	batch.add(WorldKit.tube(points, 0.0055, 7, 0.006), white_enamel(), base)
	for chip: Vector3 in [Vector3(0.03, 0.03, 0.0295), Vector3(-0.012, 0.064, 0.0405)]:
		batch.box(Vector3(0.006, 0.004, 0.001), dark(), chip, 0.0004, Vector3(0.0, rad_to_deg(atan2(chip.x, chip.z)), 20.0), base)


## The rack: a frame of steel with decks of wood. The top of each deck is a height of
## `GarageLayout`.
static func rack(batch: WorldBatch) -> void:
	var box: AABB = GarageLayout.RACK
	var deck: ORMMaterial3D = WorldMats.scan("plywood", "1k", 0.5, Color(0.75, 0.7, 0.62))
	for x: float in [box.position.x + 0.02, box.end.x - 0.02]:
		for z: float in [box.position.z + 0.02, box.end.z - 0.02]:
			batch.box(Vector3(0.04, box.size.y, 0.04), frame_steel(), Vector3(x, box.size.y / 2.0, z), 0.004)
			batch.box(Vector3(0.07, 0.006, 0.07), frame_steel(), Vector3(x, 0.003, z), 0.001)
	var levels: Array[float] = [GarageLayout.SHELVES[1], GarageLayout.SHELVES[0], GarageLayout.TOP_SHELF]
	for level: float in levels:
		batch.box(Vector3(box.size.x - 0.07, 0.014, box.size.z - 0.02), deck,
				Vector3(box.get_center().x, level - 0.007, box.get_center().z), 0.002)
		for z: float in [box.position.z + 0.02, box.end.z - 0.02]:
			batch.box(Vector3(box.size.x - 0.04, 0.05, 0.025), frame_steel(), Vector3(box.get_center().x, level - 0.039, z), 0.003)
		for x: float in [box.position.x + 0.02, box.end.x - 0.02]:
			batch.box(Vector3(0.025, 0.05, box.size.z - 0.04), frame_steel(), Vector3(x, level - 0.039, box.get_center().z), 0.003)
	# Two flat bars cross on the back, and one of them is bent.
	var long: float = Vector2(box.size.x, 1.3).length()
	var lean: float = rad_to_deg(atan2(1.3, box.size.x))
	batch.box(Vector3(long, 0.025, 0.003), frame_steel(), Vector3(box.get_center().x, 1.1, box.position.z + 0.004), 0.001, Vector3(0.0, 0.0, lean))
	batch.box(Vector3(long, 0.025, 0.003), frame_steel(), Vector3(box.get_center().x, 1.1, box.position.z + 0.008), 0.001, Vector3(0.0, 0.0, -lean - 1.5))


## The workbench: thick boards on a frame of square wood, and a lower board for boxes.
static func bench(batch: WorldBatch) -> void:
	var box: AABB = GarageLayout.BENCH
	var wood: ORMMaterial3D = WorldMats.scan("wood_table_worn", "1k", 0.55)
	var leg: ORMMaterial3D = WorldMats.scan("wood_table_worn", "1k", 0.55, Color(0.7, 0.66, 0.6))
	for plank: int in 4:
		var wide: float = box.size.x / 4.0
		batch.box(Vector3(wide - 0.004, 0.045, box.size.z + (0.012 if plank == 1 else 0.0)), wood,
				Vector3(box.position.x + wide * (float(plank) + 0.5), box.size.y - 0.0225, box.get_center().z), 0.004,
				Vector3(0.0, 0.5 if plank == 2 else 0.0, 0.0))
	for x: float in [box.position.x + 0.06, box.end.x - 0.06]:
		for z: float in [box.position.z + 0.06, box.end.z - 0.06]:
			batch.box(Vector3(0.07, box.size.y - 0.045, 0.07), leg, Vector3(x, (box.size.y - 0.045) / 2.0, z), 0.004)
	for x: float in [box.position.x + 0.06, box.end.x - 0.06]:
		batch.box(Vector3(0.035, 0.09, box.size.z - 0.12), leg, Vector3(x, box.size.y - 0.09, box.get_center().z), 0.003)
		batch.box(Vector3(0.035, 0.07, box.size.z - 0.12), leg, Vector3(x, 0.22, box.get_center().z), 0.003)
	batch.box(Vector3(box.size.x - 0.08, 0.018, box.size.z - 0.1), WorldMats.scan("plywood", "1k", 0.5),
			Vector3(box.get_center().x, 0.264, box.get_center().z), 0.002)
	# A pale mat against static, where the case and the free parts lie. Dark parts show well on it.
	var mat_from: float = BenchLayout.free_place(0).z - BenchLayout.FREE_CELL.x / 2.0 - 0.02
	var mat_to: float = BenchLayout.case_z() + BenchLayout.USUAL_CASE.x / 2.0 + 0.035
	batch.box(Vector3(box.size.x - 0.02, 0.003, mat_to - mat_from), WorldMats.bench_mat(),
			Vector3(box.get_center().x, box.size.y + 0.0015, (mat_from + mat_to) / 2.0), 0.001)
	batch.box(Vector3(box.size.x - 0.05, 0.0005, 0.004), WorldMats.paint(Color(0.5, 0.48, 0.4), 0.8), Vector3(box.get_center().x, box.size.y + 0.0033, mat_to - 0.45), 0.0)
	# The paper for the list of the parts, on a board with a clip.
	var list: AABB = BenchLayout.list_box()
	batch.box(Vector3(list.size.x + 0.02, 0.004, list.size.z + 0.02), WorldMats.scan("plywood", "1k", 0.5, Color(0.6, 0.5, 0.4)),
			Vector3(list.get_center().x, box.size.y + 0.002, list.get_center().z), 0.002, Vector3(0.0, -2.0, 0.0))
	# The sheet has the fibers, the creases, and the edge of each paper of the game. Its
	# top is at the wall, so a person in front of the bench reads it.
	var lies: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)).rotated(Vector3.UP, deg_to_rad(-2.0))
	batch.add(paper_sheet(Vector2(list.size.z, list.size.x)), WorldMats.sheet_paper(),
			Transform3D(lies, Vector3(list.get_center().x, box.size.y + 0.0046, list.get_center().z)))
	batch.box(Vector3(0.018, 0.012, 0.07), frame_steel(), Vector3(list.end.x - 0.004, box.size.y + 0.01, list.get_center().z), 0.003)
	# The slip of paper in front of the case.
	var slip: AABB = BenchLayout.slip_box()
	batch.add(paper_sheet(Vector2(slip.size.z, slip.size.x)), WorldMats.sheet_paper(), Transform3D(
			Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)), slip.get_center()))
	# The wide sheet on the wall above the bench. It faces the room. Two strips of tape
	# hold its low corners, because the tape at its top is above the view of the bench.
	var wall: AABB = BenchLayout.wall_sheet_box()
	var faces_room: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	batch.add(paper_sheet(Vector2(wall.size.z, wall.size.y)), WorldMats.sheet_paper(), Transform3D(faces_room, wall.get_center()))
	var strip: QuadMesh = QuadMesh.new()
	strip.size = GarageLayout.NOTE_TAPE * 1.3
	for end: float in [-1.0, 1.0]:
		batch.add(strip, WorldMats.masking_tape(), Transform3D(faces_room.rotated(Vector3(-1.0, 0.0, 0.0), deg_to_rad(38.0 * end)),
				Vector3(wall.position.x - 0.0012, wall.position.y + 0.03, wall.get_center().z + end * (wall.size.z / 2.0 - 0.006))))
		batch.add(strip, WorldMats.masking_tape(), Transform3D(faces_room.rotated(Vector3(-1.0, 0.0, 0.0), deg_to_rad(-4.0 * end)),
				Vector3(wall.position.x - 0.0012, wall.end.y - 0.004, wall.get_center().z + end * wall.size.z * 0.3)))
	# The box of the power switch of the test bench: a rocker, and two sockets for its lamps.
	var switch_box: AABB = BenchLayout.switch_box()
	batch.box(switch_box.size, WorldMats.paint(Color(0.3, 0.32, 0.34), 0.5, 0.6, 8.0, 0.2, 10.0, 0.5), switch_box.get_center(), 0.006)
	batch.box(Vector3(0.034, 0.012, 0.05), WorldMats.paint(Color(0.6, 0.08, 0.06), 0.4), switch_box.position + switch_box.size * Vector3(0.35, 1.0, 0.5), 0.004, Vector3(0.0, 0.0, -8.0))
	for kind: String in ["good", "bad"]:
		batch.rod(0.008, 0.004, dark(), BenchLayout.lamp_point(kind), Vector3.ZERO, 14)
	batch.add(WorldKit.tube(PackedVector3Array([
		switch_box.position + switch_box.size * Vector3(0.5, 0.5, 0.9), switch_box.position + Vector3(switch_box.size.x * 0.4, 0.006, switch_box.size.z + 0.08),
		Vector3(switch_box.position.x - 0.05, box.size.y + 0.006, switch_box.end.z + 0.3), Vector3(switch_box.position.x + 0.02, box.size.y + 0.006, box.end.z - 0.3),
	]), 0.004, 6, 0.03), dark())


## A flat sheet of paper with its middle at the origin. It looks to +Z, and its top is
## at +Y. Its edge is the edge of `PaperArt`, so it is not exactly straight.
static func paper_sheet(size: Vector2) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The edge is made for a sheet in pixels: one pixel is one millimeter here.
	var edge: PackedVector2Array = PaperArt.edge_points(Rect2(Vector2.ZERO, size * 1000.0))
	var count: int = edge.size()
	for index: int in count:
		for flat: Vector2 in [size * 500.0, edge[index], edge[(index + 1) % count]]:
			st.set_normal(Vector3(0.0, 0.0, 1.0))
			st.set_uv(flat / (size * 1000.0))
			st.add_vertex(Vector3(flat.x / 1000.0 - size.x / 2.0, size.y / 2.0 - flat.y / 1000.0, 0.0))
	st.generate_tangents()
	return st.commit()


## A board of pressed wood with holes for hooks.
static func pegboard(batch: WorldBatch, middle: Vector3, size: Vector2) -> void:
	batch.box(Vector3(size.x, size.y, 0.012), WorldMats.holes(Color(0.5, 0.37, 0.23), 0.0254, 0.62, 0.0), middle, 0.002)
	for x: float in [-size.x / 2.0 + 0.03, size.x / 2.0 - 0.03]:
		for y: float in [-size.y / 2.0 + 0.03, size.y / 2.0 - 0.03]:
			batch.rod(0.006, 0.004, frame_steel(), middle + Vector3(x, y, 0.007), Vector3(90.0, 0.0, 0.0), 8)


## A long lamp that hangs on two chains above the rack. `tube_light` is the surface that gives light.
static func shop_light(batch: WorldBatch, at: Vector3, tube_light: Material) -> void:
	var base: Transform3D = WorldBatch.place(at, Vector3(18.0, 0.0, 1.2))
	batch.box(Vector3(1.24, 0.045, 0.14), white_enamel(), Vector3.ZERO, 0.008, Vector3.ZERO, base)
	batch.box(Vector3(1.18, 0.02, 0.1), tube_light, Vector3(0.0, -0.03, 0.0), 0.008, Vector3.ZERO, base)
	for x: float in [-0.5, 0.5]:
		var top: float = GarageLayout.ROOM.size.y - at.y
		batch.rod(0.003, top, frame_steel(), at + Vector3(x, top / 2.0, 0.0), Vector3.ZERO, 5)
	batch.add(WorldKit.tube(PackedVector3Array([
		at + Vector3(0.6, 0.02, 0.0), at + Vector3(0.75, 0.2, -0.1), at + Vector3(0.7, GarageLayout.ROOM.size.y - at.y, -0.3),
	]), 0.004, 5, 0.05), dark())


## The box fan. It stands on the floor at the origin and blows to +Z. Its blades are not here.
static func box_fan(batch: WorldBatch, base: Transform3D) -> void:
	var up: Transform3D = base * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0))
	var shell: StandardMaterial3D = WorldMats.paint(Color(0.55, 0.56, 0.52), 0.5, 0.0, 6.0, 0.08, 3.0, 0.6)
	batch.add(WorldKit.fan_frame(0.5, 0.15, 0.225), shell, up)
	var wire: StandardMaterial3D = WorldMats.paint(Color(0.5, 0.5, 0.5), 0.4, 0.9)
	for side: float in [-0.07, 0.07]:
		for ring: float in [0.07, 0.13, 0.19, 0.225]:
			var points: PackedVector3Array = PackedVector3Array()
			for step: int in 25:
				points.append(Vector3(cos(TAU * float(step) / 24.0) * ring, sin(TAU * float(step) / 24.0) * ring, side))
			batch.add(WorldKit.tube(points, 0.0018, 4, 0.03), wire, up)
		for spoke: int in 12:
			var way: Vector3 = Vector3(cos(TAU * float(spoke) / 12.0), sin(TAU * float(spoke) / 12.0), 0.0)
			batch.rod(0.0015, 0.19, wire, way * 0.13 + Vector3(0.0, 0.0, side), Vector3(0.0, 0.0, rad_to_deg(atan2(way.y, way.x)) - 90.0), 4, up)
	batch.rod(0.05, 0.06, dark(), Vector3(0.0, 0.0, -0.02), Vector3(90.0, 0.0, 0.0), 16, up)
	batch.rod(0.018, 0.02, dark(), Vector3(0.19, 0.26, 0.0), Vector3.ZERO, 12, up)
	for x: float in [-0.19, 0.19]:
		batch.box(Vector3(0.05, 0.05, 0.24), shell, Vector3(x, 0.025, 0.0), 0.008, Vector3.ZERO, base)
	# One corner has tape on it.
	batch.box(Vector3(0.09, 0.05, 0.152), WorldMats.paint(Color(0.55, 0.52, 0.4), 0.6, 0.0, 6.0, 0.5, 60.0), Vector3(-0.215, 0.21, 0.0), 0.002, Vector3(0.0, 0.0, 8.0), up)


## The marks of one place of the rack, so that two PCs never look the same. `seed` is the
## place. `base` is the place of the PC, and `body` is its depth, height, and width.
static func pc_wear(batch: WorldBatch, base: Transform3D, body: Vector3, seed: int) -> void:
	var tape: StandardMaterial3D = WorldMats.paint(Color(0.78, 0.72, 0.52), 0.6, 0.0, 6.0, 0.5, 60.0)
	var front: float = body.x / 2.0 + 0.0012
	var side: float = body.z / 2.0 + 0.0012
	match seed % 8:
		0:
			# Tape holds the front.
			batch.box(Vector3(0.0006, 0.045, body.z * 0.8), tape, Vector3(front, body.y * 0.62, 0.0), 0.0, Vector3(14.0, 0.0, 0.0), base)
		1:
			# A yellow note on the front, and dust on the top.
			batch.box(Vector3(0.0006, 0.075, 0.075), WorldMats.paint(Color(0.9, 0.8, 0.3), 0.85, 0.0, 8.0, 0.3, 30.0),
					Vector3(front, body.y * 0.74, 0.01), 0.0, Vector3(-6.0, 0.0, 0.0), base)
			batch.box(Vector3(body.x - 0.02, 0.0008, body.z - 0.02), WorldMats.dust(), Vector3(0.0, body.y + 0.0147, 0.0), 0.0, Vector3.ZERO, base)
		2:
			# A cable of a drive hangs out of the open side.
			batch.add(WorldKit.tube(PackedVector3Array([
				Vector3(body.x * 0.2, body.y * 0.3, side - 0.05), Vector3(body.x * 0.24, body.y * 0.2, side + 0.03),
				Vector3(body.x * 0.22, 0.03, side + 0.06), Vector3(body.x * 0.1, -0.03, side + 0.075), Vector3(body.x * 0.02, -0.08, side + 0.07),
			]), 0.0035, 6, 0.02), WorldMats.paint(Color(0.75, 0.1, 0.08), 0.5, 0.0, 10.0, 0.2, 60.0), base)
		3:
			# Two strips of tape make a cross on the front.
			for turn: float in [-38.0, 38.0]:
				batch.box(Vector3(0.0006, 0.035, body.z * 0.7), tape, Vector3(front, body.y * 0.3, 0.0), 0.0, Vector3(turn, 0.0, 0.0), base)
		4:
			# A paper with a number, fixed with tape at the top bar.
			batch.box(Vector3(0.09, 0.12, 0.0006), WorldMats.paint(Color(0.86, 0.84, 0.74), 0.85, 0.0, 8.0, 0.3, 30.0),
					Vector3(-body.x * 0.28, body.y * 0.2, side), 0.0, Vector3(0.0, 0.0, 5.0), base)
			batch.box(Vector3(0.05, 0.02, 0.0008), tape, Vector3(-body.x * 0.28, body.y * 0.2 + 0.06, side + 0.0004), 0.0, Vector3(0.0, 0.0, -8.0), base)
		5:
			# Much dust on the top, and a yellow cable over the edge.
			batch.box(Vector3(body.x - 0.02, 0.0008, body.z - 0.02), WorldMats.dust(), Vector3(0.0, body.y + 0.0147, 0.0), 0.0, Vector3.ZERO, base)
			batch.add(WorldKit.tube(PackedVector3Array([
				Vector3(-body.x * 0.3, body.y * 0.55, side - 0.04), Vector3(-body.x * 0.32, body.y * 0.45, side + 0.035),
				Vector3(-body.x * 0.3, 0.05, side + 0.06), Vector3(-body.x * 0.36, -0.04, side + 0.07),
			]), 0.003, 6, 0.02), WorldMats.paint(Color(0.8, 0.68, 0.1), 0.5, 0.0, 10.0, 0.2, 60.0), base)
		6:
			# A strip of tape with nothing on it, low on the front.
			batch.box(Vector3(0.0006, 0.03, body.z * 0.5), tape, Vector3(front, body.y * 0.16, -0.02), 0.0, Vector3(-4.0, 0.0, 0.0), base)
		_:
			# A blue note at the side of the front, and a screwdriver that somebody forgot is not here: only the note.
			batch.box(Vector3(0.0006, 0.07, 0.07), WorldMats.paint(Color(0.45, 0.68, 0.85), 0.85, 0.0, 8.0, 0.3, 30.0),
					Vector3(front, body.y * 0.5, -0.03), 0.0, Vector3(8.0, 0.0, 0.0), base)


## The words on the paper or the note of a PC that has one, with their place in the
## space of the PC: the text, the place, the turn in degrees, and the size of one point.
## A paper with no words looks like a note that lost its text. An empty list means that
## the PC has no paper.
static func pc_wear_words(body: Vector3, seed: int) -> Array:
	var front: float = body.x / 2.0 + 0.002
	var side: float = body.z / 2.0 + 0.002
	match seed % 8:
		1:
			return ["loud\nfan", Vector3(front, body.y * 0.74, 0.01), Vector3(-6.0, 90.0, 0.0), 0.0002]
		4:
			return ["No. %d" % (seed + 1), Vector3(-body.x * 0.28, body.y * 0.2 - 0.004, side), Vector3(0.0, 0.0, 5.0), 0.00032]
		7:
			return ["new\npaste", Vector3(front, body.y * 0.5, -0.03), Vector3(8.0, 90.0, 0.0), 0.00018]
	return []


## A power strip on the floor: a pale bar with sockets and a switch that gives light.
static func power_strip(batch: WorldBatch, base: Transform3D, lamp: Material) -> void:
	batch.box(Vector3(0.34, 0.04, 0.06), beige(), Vector3(0.0, 0.02, 0.0), 0.006, Vector3.ZERO, base)
	for socket: int in 4:
		batch.rod(0.018, 0.004, dark(), Vector3(-0.1 + float(socket) * 0.07, 0.04, 0.0), Vector3.ZERO, 14, base)
	batch.box(Vector3(0.022, 0.006, 0.014), lamp, Vector3(-0.145, 0.041, 0.0), 0.002, Vector3.ZERO, base)


## An open package: four walls, a floor, four flaps that stand out, and pale foam in it.
static func open_box(batch: WorldBatch, base: Transform3D, size: Vector3) -> void:
	var card: StandardMaterial3D = WorldMats.paint(Color(0.6, 0.47, 0.31), 0.9, 0.0, 8.0, 0.35, 5.0, 0.5)
	var wall: float = 0.004
	batch.box(Vector3(size.x, wall, size.z), card, Vector3(0.0, wall / 2.0, 0.0), 0.0, Vector3.ZERO, base)
	for side: float in [-1.0, 1.0]:
		batch.box(Vector3(wall, size.y, size.z), card, Vector3(side * size.x / 2.0, size.y / 2.0, 0.0), 0.0, Vector3.ZERO, base)
		batch.box(Vector3(size.x, size.y, wall), card, Vector3(0.0, size.y / 2.0, side * size.z / 2.0), 0.0, Vector3.ZERO, base)
		# The flaps stand out, each at its own angle.
		batch.box(Vector3(wall, size.z * 0.48, size.z - 0.01), card,
				Vector3(side * (size.x / 2.0 + size.z * 0.17), size.y + size.z * 0.14 * (1.0 if side > 0.0 else 0.5), 0.0), 0.0, Vector3(0.0, 0.0, side * (-50.0 if side > 0.0 else -72.0)), base)
		batch.box(Vector3(size.x - 0.01, size.x * 0.3, wall), card,
				Vector3(0.0, size.y + size.x * 0.1, side * (size.z / 2.0 + size.x * 0.1)), 0.0, Vector3(side * 48.0, 0.0, 0.0), base)
	batch.box(Vector3(size.x - 0.04, size.y * 0.55, size.z - 0.04), WorldMats.paint(Color(0.82, 0.83, 0.8), 0.9, 0.0, 14.0, 0.5, 9.0), Vector3(0.0, size.y * 0.3, 0.0), 0.012, Vector3.ZERO, base)


## A flat package that leans at a wall.
static func flat_box(batch: WorldBatch, base: Transform3D, size: Vector3) -> void:
	var card: StandardMaterial3D = WorldMats.paint(Color(0.6, 0.47, 0.31), 0.9, 0.0, 8.0, 0.35, 5.0, 0.5)
	batch.box(size, card, Vector3(0.0, size.y / 2.0, size.z / 2.0), 0.003, Vector3.ZERO, base)
	batch.box(Vector3(0.05, size.y, 0.0006), WorldMats.paint(Color(0.7, 0.62, 0.42), 0.5, 0.0, 6.0, 0.4, 60.0), Vector3(0.0, size.y / 2.0, size.z + 0.0004), 0.0, Vector3.ZERO, base)


## A ball of paper on the floor.
static func paper_ball(batch: WorldBatch, at: Vector3, radius: float) -> void:
	var profile: PackedVector2Array = PackedVector2Array()
	for step: int in 6:
		var angle: float = PI * float(step) / 5.0
		profile.append(Vector2(sin(angle) * radius * (0.82 + 0.18 * float(step % 2)), radius - cos(angle) * radius))
	batch.add(WorldKit.lathe(profile, 7), WorldMats.paint(Color(0.84, 0.83, 0.78), 0.9, 0.0, 30.0, 0.9, 20.0),
			WorldBatch.place(at, Vector3(18.0, at.x * 190.0, 9.0)))


## The clock on the wall: a dark ring, a pale face, and twelve marks. Its hands are not here.
static func clock(batch: WorldBatch) -> void:
	var at: Vector3 = GarageLayout.CLOCK_AT
	var radius: float = GarageLayout.CLOCK_RADIUS
	var back: Vector3 = at + Vector3(0.0, 0.0, -0.02)
	batch.rod(radius, 0.03, dark(), back, Vector3(90.0, 0.0, 0.0), 32)
	batch.rod(radius - 0.012, 0.032, WorldMats.paint(Color(0.82, 0.8, 0.72), 0.7, 0.0, 6.0, 0.2, 4.0), back, Vector3(90.0, 0.0, 0.0), 32)
	for mark: int in 12:
		var angle: float = TAU * float(mark) / 12.0
		var is_main: bool = mark % 3 == 0
		batch.box(Vector3(0.01 if is_main else 0.006, 0.034 if is_main else 0.022, 0.002), dark(),
				at + Vector3(sin(angle), cos(angle), 0.0) * (radius - 0.034) + Vector3(0.0, 0.0, -0.003), 0.0, Vector3(0.0, 0.0, -rad_to_deg(angle)))


## The window vent: a board in one pane of the window, with a fan in it.
static func vent(batch: WorldBatch) -> void:
	var window: Rect2 = GarageLayout.WINDOW
	var pane: Vector2 = window.size / 2.0
	var middle: Vector3 = Vector3(window.end.x - pane.x / 2.0, window.end.y - pane.y / 2.0, 0.0)
	batch.box(Vector3(pane.x - 0.03, pane.y - 0.03, 0.014), WorldMats.scan("plywood", "1k", 0.5), middle + Vector3(0.0, 0.0, -0.02), 0.002)
	batch.add(WorldKit.fan_frame(0.3, 0.06, 0.135), WorldMats.paint(Color(0.16, 0.17, 0.18), 0.5, 0.3, 6.0, 0.1, 4.0, 0.6),
			Transform3D(Basis.IDENTITY, middle + Vector3(0.0, 0.0, 0.02)))
	for bar: float in [-0.07, 0.0, 0.07]:
		batch.box(Vector3(sqrt(0.135 * 0.135 - bar * bar) * 2.0, 0.006, 0.004), frame_steel(), middle + Vector3(0.0, bar, 0.052), 0.001)
	batch.rod(0.03, 0.03, dark(), middle + Vector3(0.0, 0.0, 0.03), Vector3(90.0, 0.0, 0.0), 12)
	batch.add(WorldKit.tube(PackedVector3Array([
		middle + Vector3(0.12, -0.15, 0.03), middle + Vector3(0.16, -0.3, 0.02), middle + Vector3(0.2, -0.7, 0.03),
		middle + Vector3(0.24, -1.0, 0.03),
	]), 0.004, 5, 0.04), dark())


## Three small fans on a bar at the top of the rack. They blow down into the PCs.
static func rack_fans(batch: WorldBatch) -> void:
	var at: Vector3 = GarageLayout.RACK_FANS_AT
	var tilt: Transform3D = WorldBatch.place(at, Vector3(35.0, 0.0, 0.0))
	batch.box(Vector3(0.46, 0.14, 0.012), frame_steel(), Vector3(0.0, 0.0, -0.019), 0.003, Vector3.ZERO, tilt)
	for fan: int in 3:
		PartModel.add_fan(batch, tilt * Transform3D(Basis.IDENTITY, Vector3(float(fan - 1) * 0.14, 0.0, 0.0)), 0.12)
	for x: float in [-0.2, 0.2]:
		batch.box(Vector3(0.02, 0.2, 0.004), frame_steel(), at + Vector3(x, -0.09, -0.06), 0.001, Vector3(-25.0, 0.0, 0.0))
	batch.add(WorldKit.tube(PackedVector3Array([
		at + Vector3(0.23, 0.0, -0.02), at + Vector3(0.5, -0.1, -0.1), at + Vector3(0.9, -0.12, -0.3), at + Vector3(1.0, -0.4, -0.44),
	]), 0.003, 5, 0.04), dark())


## The portable air conditioner, with its hose to a board in the window.
static func air_conditioner(batch: WorldBatch) -> void:
	var box: AABB = GarageLayout.AC
	var shell: StandardMaterial3D = WorldMats.paint(Color(0.62, 0.62, 0.58), 0.45, 0.0, 6.0, 0.08, 3.0, 0.6)
	var middle: Vector3 = box.get_center()
	batch.box(Vector3(box.size.x, box.size.y - 0.04, box.size.z), shell, middle + Vector3(0.0, 0.02, 0.0), 0.03)
	for louver: int in 6:
		batch.box(Vector3(box.size.x - 0.07, 0.012, 0.01), dark(), Vector3(middle.x, box.size.y - 0.12 - float(louver) * 0.03, box.end.z - 0.002), 0.002, Vector3(-30.0, 0.0, 0.0))
	batch.box(Vector3(0.16, 0.004, 0.07), dark(), Vector3(middle.x, box.size.y + 0.001, middle.z + 0.06), 0.001)
	batch.box(Vector3(box.size.x - 0.06, 0.2, 0.004), WorldMats.holes(Color(0.4, 0.4, 0.38), 0.006, 0.6, 0.0), Vector3(middle.x, 0.2, box.end.z - 0.001), 0.001)
	for x: float in [box.position.x + 0.05, box.end.x - 0.05]:
		for z: float in [box.position.z + 0.05, box.end.z - 0.05]:
			batch.rod(0.02, 0.03, dark(), Vector3(x, 0.02, z), Vector3(0.0, 0.0, 90.0), 10)
	# The hose goes up to the low left pane of the window, which is above the unit.
	var window: Rect2 = GarageLayout.WINDOW
	var pane: Vector2 = window.size / 2.0
	var hole: Vector3 = Vector3(window.position.x + pane.x / 2.0, window.position.y + pane.y / 2.0, 0.0)
	var hose: StandardMaterial3D = WorldMats.paint(Color(0.6, 0.6, 0.57), 0.6, 0.0, 6.0, 0.08, 3.0, 0.6)
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(middle.x, box.size.y - 0.08, box.position.z + 0.05), Vector3(middle.x + 0.04, box.size.y + 0.25, box.position.z + 0.09),
		Vector3(middle.x - 0.02, 1.2, 0.2), Vector3(hole.x + 0.03, hole.y - 0.16, 0.17), Vector3(hole.x, hole.y - 0.02, 0.1),
		hole + Vector3(0.0, 0.0, 0.02),
	]), 0.065, 12, 0.012, 0.09), hose)
	batch.box(Vector3(pane.x - 0.03, pane.y - 0.03, 0.014), WorldMats.scan("plywood", "1k", 0.5), hole + Vector3(0.0, 0.0, -0.02), 0.002)
	batch.rod(0.085, 0.02, shell, hole + Vector3(0.0, 0.0, 0.0), Vector3(90.0, 0.0, 0.0), 20)
	# Tape holds the board in the window.
	var tape: StandardMaterial3D = WorldMats.paint(Color(0.55, 0.52, 0.4), 0.6, 0.0, 6.0, 0.5, 60.0)
	batch.box(Vector3(pane.x, 0.04, 0.002), tape, hole + Vector3(0.0, pane.y / 2.0 - 0.02, -0.012), 0.0005, Vector3(0.0, 0.0, 1.5))


## The large door of the garage, in the right wall. A wide window shows it.
static func door(batch: WorldBatch) -> void:
	var metal: ORMMaterial3D = WorldMats.scan("painted_metal_shutter", "1k", 2.0)
	var x: float = GarageLayout.ROOM.end.x - 0.03
	for panel: int in 5:
		batch.box(Vector3(0.04, 0.43, 2.5), metal, Vector3(x, 0.22 + float(panel) * 0.44, 3.0), 0.006)
	for z: float in [1.7, 4.3]:
		batch.box(Vector3(0.05, 2.3, 0.05), frame_steel(), Vector3(x - 0.03, 1.15, z), 0.004)
	batch.box(Vector3(0.05, 0.05, 2.65), frame_steel(), Vector3(x - 0.03, 2.3, 3.0), 0.004)
