class_name PartModel
extends RefCounted
## The 3D shape of each PC part, from the values of `Part`. All functions are static.
## A PC adds its parts to one batch with `add_build`. `make` gives one part alone, for a
## picture or for the hand of the player. No part has a logo or the design of a maker.

static func steel() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.075, 0.078, 0.086), 0.52, 0.3, 10.0, 0.3, 50.0, 0.7)


static func plastic() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.03, 0.03, 0.034), 0.45, 0.0, 30.0, 0.15, 20.0, 0.4)


static func gray() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.2, 0.21, 0.23), 0.4, 0.9, 16.0, 0.2, 40.0)


static func alu() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.5, 0.51, 0.53), 0.46, 1.0, 40.0, 0.15, 20.0)


static func copper() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.7, 0.36, 0.2), 0.42, 1.0, 40.0, 0.15, 20.0)


static func rubber() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.012, 0.012, 0.013), 0.85, 0.0, 12.0, 0.4, 60.0)


static func cream() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.66, 0.62, 0.5), 0.5, 0.0, 30.0, 0.15, 20.0, 0.5)


static func sleeve() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.016, 0.016, 0.018), 0.75, 0.0, 5.0, 0.6, 120.0)


static func mesh_sheet() -> StandardMaterial3D:
	return WorldMats.holes(Color(0.12, 0.125, 0.135), 0.003, 0.45, 0.5)


static func blade() -> StandardMaterial3D:
	var made: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.05, 0.055), 0.35, 0.0, 40.0, 0.1, 20.0)
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


## One part alone. Its place is the place that it has in a usual PC, moved to the middle.
static func make(part: Part, is_installed: bool) -> Node3D:
	var pc: PcModel = PcModel.new()
	var holder: PcBuild = PcBuild.new()
	pc.build = holder
	var batch: WorldBatch = WorldBatch.new()
	match part.type:
		"case":
			pc.build.place(part)
			pc.set_build(pc.build)
			add_case(batch, pc)
		"motherboard":
			add_board(batch, pc, part)
		"cpu":
			add_cpu(batch, pc, null)
		"cooler":
			add_cooler(batch, pc, null, part)
		"memory":
			add_memory(batch, pc, null, [part] as Array[Part])
		"gpu":
			add_card(batch, pc, null, part, 0)
		"storage":
			add_drive(batch, pc, 0)
		"psu":
			add_supply(batch, pc, part)
	var out: Node3D = Node3D.new()
	var mesh: MeshInstance3D = batch.node(out)
	var box: AABB = mesh.get_aabb()
	mesh.position = -box.get_center()
	if not is_installed:
		mesh.position.y = -box.position.y
	out.set_meta("size", box.size)
	pc.free()
	return out


## The number of steps in which a scene builds one PC, so that no frame is long.
const STEPS: int = 4


## Adds all parts of the build of a PC.
static func add_build(batch: WorldBatch, pc: PcModel) -> void:
	for step: int in STEPS:
		add_step(batch, pc, step)


## Adds one group of the parts of a PC: the case, the board, the cooler, or all others.
static func add_step(batch: WorldBatch, pc: PcModel, step: int) -> void:
	var board: Part = pc.part("motherboard")
	match step:
		0:
			if pc.part("case") != null:
				add_case(batch, pc)
		1:
			if board != null:
				add_board(batch, pc, board)
		2:
			if board != null and pc.part("cooler") != null:
				add_cooler(batch, pc, board, pc.part("cooler"))
			elif board != null and pc.part("cpu") != null:
				add_cpu(batch, pc, board)
		_:
			if board != null:
				add_memory(batch, pc, board, pc.build.parts_in("memory"))
				var cards: Array[Part] = pc.build.parts_in("gpu")
				for index: int in cards.size():
					add_card(batch, pc, board, cards[index], index)
				add_cables(batch, pc, board)
			for index: int in mini(pc.build.parts_in("storage").size(), 2):
				add_drive(batch, pc, index)


# ------------------------------------------------------------------- the case

static func add_case(batch: WorldBatch, pc: PcModel) -> void:
	var d: float = pc.depth
	var h: float = pc.height
	var w: float = pc.width
	var y0: float = PcModel.Y0
	var t: float = PcModel.T
	var mid: float = y0 + h / 2.0
	batch.box(Vector3(d, t, w), steel(), Vector3(0.0, y0 + t / 2.0, 0.0), 0.001)
	batch.box(Vector3(d, t, w), steel(), Vector3(0.0, y0 + h - t / 2.0, 0.0), 0.0015)
	batch.box(Vector3(t, h, w), steel(), Vector3(-d / 2.0 + t / 2.0, mid, 0.0), 0.001)
	batch.box(Vector3(d, h, t), steel(), Vector3(0.0, mid, -w / 2.0 + t / 2.0), 0.0015)
	# The front: a frame with a sheet of fine mesh.
	batch.box(Vector3(0.024, h, w), plastic(), Vector3(d / 2.0 - 0.012, mid, 0.0), 0.004)
	batch.box(Vector3(0.003, h - 0.03, w - 0.03), mesh_sheet(), Vector3(d / 2.0 + 0.0008, mid, 0.0), 0.001)
	# The lip of the open side.
	for y: float in [y0 + 0.005, y0 + h - 0.005]:
		batch.box(Vector3(d - 0.02, 0.01, 0.006), steel(), Vector3(-0.008, y, w / 2.0 - 0.003), 0.001)
	batch.box(Vector3(0.01, h, 0.006), steel(), Vector3(-d / 2.0 + 0.005, mid, w / 2.0 - 0.003), 0.001)
	# The plate that holds the board, with two rubber rings for the cables.
	var tray: float = pc.tray_z()
	batch.box(Vector3(d - 0.03, h - 0.012, 0.002), steel(), Vector3(-0.003, mid, tray), 0.0005)
	for y: float in [y0 + h - 0.1, y0 + h - 0.23]:
		batch.box(Vector3(0.024, 0.075, 0.004), rubber(), Vector3(d / 2.0 - 0.115, y, tray + 0.002), 0.002)
	# The cover of the power supply, with a sheet of mesh and dust on it.
	var cover: float = pc.floor_y() - y0 - t
	batch.box(Vector3(d - 0.03, cover, w - 0.03), steel(), Vector3(-0.003, y0 + t + cover / 2.0, 0.004), 0.003)
	batch.box(Vector3(0.16, 0.0015, 0.09), mesh_sheet(), Vector3(-0.07, pc.floor_y() + 0.0005, 0.02), 0.0005)
	batch.box(Vector3(d - 0.04, 0.0005, w - 0.04), WorldMats.dust(), Vector3(-0.01, pc.floor_y() + 0.0015, 0.004), 0.0)
	# The top: a filter, the button, the ports, and dust.
	batch.box(Vector3(d * 0.65, 0.0016, w * 0.7), mesh_sheet(), Vector3(-0.03, y0 + h + 0.0004, 0.0), 0.0006)
	batch.rod(0.009, 0.003, gray(), Vector3(d / 2.0 - 0.04, y0 + h + 0.0012, w * 0.28), Vector3.ZERO, 20)
	for port: int in 2:
		batch.box(Vector3(0.007, 0.0012, 0.014), WorldMats.paint(Color(0.02, 0.05, 0.2), 0.4),
				Vector3(d / 2.0 - 0.04, y0 + h + 0.0004, 0.02 - float(port) * 0.024), 0.0003)
	batch.box(Vector3(d - 0.01, 0.0005, w - 0.01), WorldMats.dust(), Vector3(0.0, y0 + h + 0.0013, 0.0), 0.0)
	# The feet, and the screws of the open side.
	for x: float in [-d / 2.0 + 0.05, d / 2.0 - 0.05]:
		for z: float in [-w / 2.0 + 0.035, w / 2.0 - 0.035]:
			batch.rod(0.016, 0.012, rubber(), Vector3(x, 0.007, z), Vector3.ZERO, 14)
	for x: float in [-d / 2.0 + 0.012, d / 2.0 - 0.04]:
		for y: float in [y0 + 0.02, y0 + h - 0.02]:
			batch.rod(0.004, 0.002, gray(), Vector3(x, y, w / 2.0 - 0.0005), Vector3(90.0, 0.0, 0.0), 10)
	# The fan at the rear.
	add_fan(batch, WorldBatch.place(pc.rear_fan(), Vector3(0.0, 90.0, 0.0)), 0.12)
	batch.add(WorldKit.fan_blades(7, 0.019, 0.0545, 0.006), blade(), WorldBatch.place(pc.rear_fan(), Vector3(0.0, 90.0, 25.0)))


## The frame of one fan with its hub and its arms. Its axis is Z. The blades are not here.
static func add_fan(batch: WorldBatch, at: Transform3D, side: float) -> void:
	batch.add(WorldKit.fan_frame(side, 0.025, side * 0.47), plastic(), at)
	batch.rod(side * 0.17, 0.02, plastic(), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), 20, at)
	batch.rod(side * 0.13, 0.0006, WorldMats.paint(Color(0.3, 0.31, 0.33), 0.35, 0.6), Vector3(0.0, 0.0, 0.0102),
			Vector3(90.0, 0.0, 0.0), 20, at)
	for arm: int in 4:
		var angle: float = TAU * float(arm) / 4.0 + 0.5
		batch.box(Vector3(side * 0.5, 0.004, 0.003), plastic(),
				Vector3(side * 0.25, 0.0, -0.011).rotated(Vector3.BACK, angle), 0.001, Vector3(0.0, 0.0, rad_to_deg(angle)), at)


# ------------------------------------------------------------------- the board

static func add_board(batch: WorldBatch, pc: PcModel, board: Part) -> void:
	var size: Vector2 = PartSizes.size_mm(board, PartArt.View.FREE)
	var zb: float = pc.board_z()
	batch.box(Vector3(size.x / 1000.0, size.y / 1000.0, 0.0016), WorldMats.board(size / 1000.0),
			pc.from_board(size.x / 2.0, size.y / 2.0, -0.0008), 0.0003)
	var socket: Vector2 = PartSizes.socket(board)
	# The ports at the rear, below a cover, and the two coolers of the power stage.
	batch.box(Vector3(0.046, 0.15, 0.036), plastic(), pc.from_board(23.0, 78.0, 0.018), 0.005)
	batch.box(Vector3(0.004, 0.11, 0.002), gray(), pc.from_board(30.0, 78.0, 0.0365), 0.0005)
	_fins(batch, pc.from_board(58.0, socket.y + 4.0, 0.013), Vector3(0.018, 0.075, 0.026), 7, 1)
	_fins(batch, pc.from_board(socket.x + 5.0, 24.0, 0.011), Vector3(0.07, 0.016, 0.022), 9, 0)
	# The socket, below the cooler.
	batch.box(Vector3(0.05, 0.05, 0.004), WorldMats.paint(Color(0.12, 0.12, 0.13), 0.4, 0.2), pc.from_board(socket.x, socket.y, 0.002), 0.001)
	# The slots of the memory and of the cards, and the plugs of the power.
	for slot: int in PartSizes.memory_count(board):
		var place: Rect2 = PartSizes.memory_slot(board, slot)
		batch.box(Vector3(0.0065, place.size.y / 1000.0 + 0.008, 0.009), plastic() if slot % 2 == 0 else gray(),
				pc.from_board(place.get_center().x, place.get_center().y, 0.0045), 0.0008)
	for slot: int in PartSizes.card_count(board):
		var bar: Rect2 = PartSizes.card_slot_bar(board, slot)
		batch.box(Vector3(bar.size.x / 1000.0, bar.size.y / 1000.0, 0.011), plastic(),
				pc.from_board(bar.get_center().x, bar.get_center().y, 0.0055), 0.0008)
	batch.box(Vector3(0.011, 0.052, 0.013), cream(), pc.from_board(size.x - 8.0, socket.y + 12.0, 0.0065), 0.001)
	batch.box(Vector3(0.02, 0.011, 0.013), cream(), pc.from_board(45.0, 7.0, 0.0065), 0.001)
	# The cooler of the chipset, the battery, the ports of the drives, and small parts.
	batch.box(Vector3(0.05, 0.046, 0.007), gray(), pc.from_board(size.x - 62.0, size.y - 62.0, 0.0035), 0.0015, Vector3(0.0, 0.0, 12.0))
	batch.rod(0.01, 0.003, alu(), pc.from_board(socket.x + 20.0, size.y - 95.0, 0.0035), Vector3(90.0, 0.0, 0.0), 14)
	for port: int in 3:
		batch.box(Vector3(0.012, 0.016, 0.007), plastic(), pc.from_board(size.x - 8.0, size.y - 100.0 + float(port) * 21.0, 0.0035), 0.0008)
	var can: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.05, 0.055), 0.3, 0.6)
	for spot: Vector2 in [Vector2(-35.0, -30.0), Vector2(-35.0, -12.0), Vector2(-35.0, 6.0), Vector2(-35.0, 24.0),
			Vector2(-20.0, -43.0), Vector2(0.0, -44.0), Vector2(20.0, -43.0), Vector2(52.0, -60.0), Vector2(-50.0, 70.0)]:
		batch.rod(0.004, 0.01, can, pc.from_board(socket.x + spot.x, socket.y + spot.y, 0.005), Vector3(90.0, 0.0, 0.0), 8)
		batch.rod(0.0036, 0.0004, alu(), pc.from_board(socket.x + spot.x, socket.y + spot.y, 0.0102), Vector3(90.0, 0.0, 0.0), 8)


## Some plates of metal with gaps between them.
static func _fins(batch: WorldBatch, at: Vector3, size: Vector3, count: int, axis: int) -> void:
	batch.box(Vector3(size.x, size.y, size.z * 0.35), gray(), at - Vector3(0.0, 0.0, size.z * 0.325), 0.001)
	for index: int in count:
		var fin: Vector3 = size
		fin[axis] = size[axis] / float(count) * 0.55
		var move: Vector3 = Vector3.ZERO
		move[axis] = (float(index) + 0.5) / float(count) * size[axis] - size[axis] / 2.0
		batch.box(fin, gray(), at + move, 0.0006)


## A processor with no cooler: the lid shows.
static func add_cpu(batch: WorldBatch, pc: PcModel, board: Part) -> void:
	var at: Vector3 = pc.slot_center("cpu") if board != null else Vector3.ZERO
	batch.box(Vector3(0.04, 0.04, 0.002), WorldMats.board(Vector2(0.04, 0.04)), at - Vector3(0.0, 0.0, 0.016), 0.0003)
	batch.box(Vector3(0.034, 0.034, 0.003), alu(), at - Vector3(0.0, 0.0, 0.0135), 0.0015)


static func add_cooler(batch: WorldBatch, pc: PcModel, board: Part, cooler: Part) -> void:
	var socket: Vector3 = pc.slot_center("cpu") if board != null else Vector3(0.0, 0.0, 0.02)
	var zb: float = socket.z - 0.02
	var full: float = clampf(cooler.num("height_mm"), 40.0, 190.0) / 1000.0
	batch.box(Vector3(0.042, 0.042, 0.012), alu(), Vector3(socket.x, socket.y, zb + 0.014), 0.002)
	batch.box(Vector3(0.06, 0.012, 0.004), gray(), Vector3(socket.x, socket.y, zb + 0.022), 0.001)
	if full < 0.1:
		# A low cooler: a round block of plates, and a fan that looks out of the case.
		for ring: int in 10:
			batch.rod(0.044, 0.0012, alu(), Vector3(socket.x, socket.y, zb + 0.022 + float(ring) * (full - 0.05) / 10.0),
					Vector3(90.0, 0.0, 0.0), 24)
		add_fan(batch, WorldBatch.place(Vector3(socket.x, socket.y, zb + full - 0.0125)), 0.095)
		return
	for x: float in [-0.014, 0.014]:
		for y: float in [-0.03, -0.012, 0.012, 0.03]:
			batch.rod(0.003, full - 0.017, copper(), Vector3(socket.x + x, socket.y + y, zb + 0.02 + (full - 0.017) / 2.0),
					Vector3(90.0, 0.0, 0.0), 8)
	# The plates. Two of them are bent, as on each cooler that a hand installed.
	var count: int = int((full - 0.045) / 0.0039)
	for index: int in count:
		var lean: float = 0.0
		if index == count - 4:
			lean = 1.7
		if index == 11:
			lean = -1.2
		batch.box(Vector3(0.05, 0.116, 0.0011), alu(), Vector3(socket.x, socket.y, zb + 0.042 + float(index) * 0.0039), 0.0,
				Vector3(lean, 0.0, 0.0))
	batch.box(Vector3(0.052, 0.118, 0.002), gray(), Vector3(socket.x, socket.y, zb + full + 0.0005), 0.0008)
	add_fan(batch, WorldBatch.place(Vector3(socket.x + 0.039, socket.y, zb + full - 0.06), Vector3(0.0, 90.0, 0.0)), 0.12)
	var wire: StandardMaterial3D = WorldMats.paint(Color(0.6, 0.6, 0.62), 0.3, 1.0)
	for y: float in [-0.056, 0.056]:
		batch.add(WorldKit.tube(PackedVector3Array([
			Vector3(socket.x + 0.05, socket.y + y, zb + full - 0.11), Vector3(socket.x, socket.y + y * 1.06, zb + full - 0.09),
			Vector3(socket.x, socket.y + y * 1.06, zb + full - 0.03), Vector3(socket.x + 0.05, socket.y + y, zb + full - 0.01),
		]), 0.0008, 3, 0.03), wire)


## The sticks of all kits, in the slots that a person fills first.
static func add_memory(batch: WorldBatch, pc: PcModel, board: Part, kits: Array[Part]) -> void:
	var sticks: int = 0
	for kit: Part in kits:
		sticks += PartSizes.stick_count(kit)
	var cover: StandardMaterial3D = WorldMats.paint(Color(0.07, 0.07, 0.075), 0.36, 0.85, 30.0, 0.2, 30.0)
	var places: PackedInt32Array = PartSizes.memory_places(board, sticks) if board != null else PackedInt32Array(range(sticks))
	for index: int in places.size():
		var at: Vector3 = Vector3(float(index) * 0.0095, 0.0, 0.0)
		var long: float = PartSizes.STICK_EDGE.y / 1000.0
		if board != null:
			var place: Rect2 = PartSizes.memory_slot(board, places[index])
			at = pc.from_board(place.get_center().x, place.get_center().y)
		batch.box(Vector3(0.0015, long, 0.03), WorldMats.board(Vector2(0.03, long)), at + Vector3(0.0, 0.0, 0.02), 0.0003)
		batch.box(Vector3(0.0058, long - 0.002, 0.027), cover, at + Vector3(0.0, 0.0, 0.0245), 0.0012)
		batch.box(Vector3(0.0062, 0.04, 0.004), gray(), at + Vector3(0.0, 0.0, 0.0385), 0.001)


## One card. Its fans look down, to the cover of the power supply, as in a real tower.
static func add_card(batch: WorldBatch, pc: PcModel, board: Part, card: Part, index: int) -> void:
	var length: float = PartSizes.size_mm(card, PartArt.View.INSTALLED).x / 1000.0
	var thick: float = PartSizes.card_thick(card) / 1000.0
	var top_left: Vector3 = Vector3(-length / 2.0, thick / 2.0, 0.0)
	if board != null:
		var at: Vector2 = PartSizes.card_slot(board, index)
		top_left = pc.from_board(at.x, at.y, 0.008)
	var mid: Vector3 = top_left + Vector3(length / 2.0, -thick / 2.0, 0.054)
	batch.box(Vector3(length, 0.0022, 0.108), gray(), Vector3(mid.x, top_left.y + 0.002, mid.z), 0.0008)
	batch.box(Vector3(length - 0.002, thick - 0.004, 0.11), plastic(), Vector3(mid.x, mid.y - 0.002, mid.z + 0.001), 0.006)
	batch.box(Vector3(length * 0.45, 0.005, 0.0015), alu(), Vector3(mid.x + length * 0.1, mid.y, mid.z + 0.0562), 0.0005)
	batch.box(Vector3(0.0015, thick + 0.004, 0.12), alu(), Vector3(top_left.x - 0.001, mid.y, mid.z), 0.0004)
	for screw: Vector2 in [Vector2(0.1, -0.04), Vector2(0.1, 0.04), Vector2(0.5, -0.03), Vector2(0.5, 0.03), Vector2(0.92, -0.04), Vector2(0.92, 0.04)]:
		batch.rod(0.0025, 0.001, steel(), Vector3(top_left.x + length * screw.x, top_left.y + 0.0035, mid.z + screw.y), Vector3.ZERO, 8)
	# Each fan shows as a ring on the lower side.
	for fan: int in clampi(int(card.num("fans")), 0, 3):
		var x: float = top_left.x + length * (float(fan) + 0.5) / float(maxi(int(card.num("fans")), 1))
		batch.rod(minf(0.045, length / float(maxi(int(card.num("fans")), 1)) * 0.42), 0.002, rubber(),
				Vector3(x, mid.y - thick / 2.0 + 0.001, mid.z), Vector3.ZERO, 20)
	batch.box(Vector3(0.016, 0.012, 0.01), plastic(), Vector3(top_left.x + length * 0.8, top_left.y - 0.006, mid.z + 0.058), 0.001)


static func add_drive(batch: WorldBatch, pc: PcModel, index: int) -> void:
	var at: Vector3 = pc.slot_center("storage", index)
	batch.box(Vector3(0.07, 0.1, 0.007), plastic(), at, 0.002)
	batch.box(Vector3(0.05, 0.06, 0.0004), WorldMats.paint(Color(0.3, 0.3, 0.29), 0.6), at + Vector3(0.0, 0.005, 0.0037), 0.0)


## A power supply alone: a box of steel with a fan grid.
static func add_supply(batch: WorldBatch, pc: PcModel, supply: Part) -> void:
	var long: float = PartSizes.supply_depth(supply) / 1000.0
	batch.box(Vector3(long, PartSizes.SUPPLY_HIGH / 1000.0, 0.15), steel(), Vector3(0.0, PartSizes.SUPPLY_HIGH / 2000.0, 0.0), 0.002)
	batch.rod(0.06, 0.002, mesh_sheet(), Vector3(0.0, PartSizes.SUPPLY_HIGH / 1000.0 + 0.0005, 0.0), Vector3.ZERO, 24)
	if pc == null:
		return


# ------------------------------------------------------------------- the cables

static func add_cables(batch: WorldBatch, pc: PcModel, board: Part) -> void:
	var size: Vector2 = PartSizes.size_mm(board, PartArt.View.FREE)
	var socket: Vector2 = PartSizes.socket(board)
	var tray: float = pc.tray_z() - pc.board_z()
	# The wide cable of the board goes through the rubber ring.
	batch.add(WorldKit.tube(PackedVector3Array([
		pc.from_board(size.x - 8.0, socket.y + 12.0, 0.014), pc.from_board(size.x + 6.0, socket.y + 6.0, 0.04),
		pc.from_board(size.x + 24.0, socket.y - 4.0, 0.03), pc.from_board(size.x + 32.0, socket.y - 6.0, tray + 0.004),
	]), 0.0085, 6, 0.02), sleeve())
	# The cable of the processor comes over the top edge of the board.
	batch.add(WorldKit.tube(PackedVector3Array([
		pc.from_board(45.0, 7.0, 0.014), pc.from_board(50.0, -7.0, 0.03),
		pc.from_board(80.0, -11.0, 0.012), pc.from_board(120.0, -12.0, tray + 0.004),
	]), 0.0055, 5, 0.02), sleeve())
	# The cable of each card comes up from the cover of the power supply, with too much length.
	var cards: Array[Part] = pc.build.parts_in("gpu")
	for index: int in cards.size():
		var length: float = PartSizes.size_mm(cards[index], PartArt.View.INSTALLED).x
		var at: Vector2 = PartSizes.card_slot(board, index)
		var plug: Vector3 = pc.from_board(at.x + length * 0.8, at.y + 6.0, 0.12)
		batch.add(WorldKit.tube(PackedVector3Array([
			plug, plug + Vector3(0.005, -0.008, 0.024), plug + Vector3(0.035, -0.06, 0.03),
			Vector3(plug.x + 0.06, (plug.y + pc.floor_y()) / 2.0, plug.z - 0.005), Vector3(plug.x + 0.05, pc.floor_y() - 0.004, plug.z - 0.06),
		]), 0.0055, 5, 0.02), sleeve())
	# The thin wires of the front buttons.
	var colors: Array[Color] = [Color(0.5, 0.06, 0.05), Color(0.7, 0.7, 0.66), Color(0.05, 0.2, 0.5)]
	for index: int in 3:
		var move: float = float(index) * 3.0
		batch.add(WorldKit.tube(PackedVector3Array([
			pc.from_board(size.x - 29.0 + move, size.y - 12.0, 0.006), pc.from_board(size.x - 14.0 + move, size.y - 6.0, 0.02),
			pc.from_board(size.x + 26.0, size.y - 10.0 - move, 0.016), pc.from_board(size.x + 60.0, size.y - 40.0 - move, 0.012),
			Vector3(pc.depth / 2.0 - 0.03, pc.from_board(0.0, size.y - 130.0).y, pc.board_z() + 0.03),
		]), 0.0011, 3, 0.03), WorldMats.paint(colors[index], 0.5))
