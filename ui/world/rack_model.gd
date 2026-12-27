class_name RackModel
extends RefCounted
## The shapes of a rack case: the case with its lid open or closed, the cables in it, and
## a cheap front for a room with many PCs. The sizes come from the data of the case.
##
## The front has a space of its own: X is to the right of a person who looks at it, Y is
## up in the rack, and Z comes to the person. Its middle is the origin, and Z = 0 is the
## rear side of the two ears, which touch the rails of the rack.

## The lights of a front: no power, a good PC, or a PC with a fault.
enum Light {OFF, GOOD, BAD}

## The handles come this far out of the front, in meters.
const HANDLE: float = 0.035
## The thickness of the steel.
const T: float = 0.0012
## Half the width of the plate between the two ears.
const PLATE: float = 0.2065
const FAN_STEP: float = 0.124
const BAY: Vector2 = Vector2(0.146, 0.0415)
## The front plate goes this far into the case, so the fans start behind it.
const PLATE_DEEP: float = 0.003

static var _lamps: Dictionary[int, StandardMaterial3D] = {}
static var _fronts: Dictionary[String, ArrayMesh] = {}


## The height of a rack case, with the small gap to the next one.
static func high(box: Part) -> float:
	return box.num("rack_units") * PartSizes.RACK_UNIT / 1000.0 - 0.001


## The way from the space of the front to the space of a PC.
static func front_place(pc: PcModel) -> Transform3D:
	return Transform3D(Basis(Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)),
			Vector3(pc.depth / 2.0, pc.base_y + pc.height / 2.0, 0.0))


## The front of one rack case for a room: few triangles, and one mesh for each case,
## light, and name. The mesh is 482.6 mm wide and as high as the units of the case.
static func front_mesh(box: Part, light: Light = Light.OFF, name: String = "") -> ArrayMesh:
	var key: String = "%s/%d/%s" % [box.id, light, name]
	if _fronts.has(key):
		return _fronts[key]
	var batch: WorldBatch = WorldBatch.new()
	_front(batch, box, Transform3D.IDENTITY, light, name, false)
	for fan: int in _fans(box):
		var at: Vector3 = Vector3(_fan_x(fan), 0.0, 0.0)
		batch.box(Vector3(0.118, 0.118, 0.001), PartModel.soot(), at + Vector3(0.0, 0.0, -0.0145), 0.0)
		batch.add(WorldKit.fan_blades(7, 0.019, 0.0545, 0.004), PartModel.plastic(), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.0, -0.008)))
		batch.rod(0.02, 0.009, PartModel.plastic(), at + Vector3(0.0, 0.0, -0.008), Vector3(90.0, 0.0, 0.0), 12)
	if _fronts.size() > 100:
		_fronts.clear()
	_fronts[key] = batch.commit()
	return _fronts[key]


## A closed case with no parts, in the space of a PC.
static func closed_mesh(box: Part, light: Light = Light.OFF, name: String = "") -> ArrayMesh:
	var pc: PcModel = PcModel.new()
	var build: PcBuild = PcBuild.new()
	build.place(box)
	pc.set_build(build)
	var batch: WorldBatch = WorldBatch.new()
	_body(batch, pc, true)
	_front(batch, box, front_place(pc), light, name, true)
	_lid(batch, pc)
	pc.free()
	return batch.commit()


## A case with no lid, in the space of a PC.
static func add_case(batch: WorldBatch, pc: PcModel, is_near: bool = true) -> void:
	_body(batch, pc, is_near)
	_front(batch, pc.part("case"), front_place(pc), Light.OFF, "", is_near)


static func _fans(box: Part) -> int:
	return clampi(int(box.num("front_fans")), 1, 3)


static func _fan_x(index: int) -> float:
	return -PLATE + 0.002 + FAN_STEP * (0.5 + float(index))


# ------------------------------------------------------------------- the front

static func _front(batch: WorldBatch, box: Part, base: Transform3D, light: Light, name: String, is_near: bool) -> void:
	var tall: float = high(box)
	var fans: int = _fans(box)
	var steel: Material = PartModel.steel()
	var ear: float = PartSizes.RACK_FRONT / 2000.0 - PLATE
	for side: float in [-1.0, 1.0]:
		var x: float = side * (PLATE + ear / 2.0)
		batch.box(Vector3(ear, tall, 0.0025), steel, Vector3(x, 0.0, 0.00125), 0.0006 if is_near else 0.0, Vector3.ZERO, base)
		_handle(batch, base, side * 0.2205, is_near)
		for y: float in [-0.0762, 0.0762]:
			_ear_hole(batch, base * WorldBatch.place(Vector3(side * 0.2345, y, 0.0025), Vector3(90.0, 0.0, 0.0)), is_near)
	# The plate at the fans has a round opening with a guard for each fan.
	var wide: float = float(fans) * FAN_STEP + 0.004
	batch.add(WorldKit.cover(Vector2(wide, tall), -PLATE_DEEP, 0.003, fans, 0.055, 0.0, 48 if is_near else 20, 0.002, 0.002), steel,
			base * Transform3D(PartModel.ON_FACE, Vector3(-PLATE + wide / 2.0, 0.0, 0.0)))
	for fan: int in fans:
		_guard(batch, base * Transform3D(PartModel.ON_FACE, Vector3(_fan_x(fan), 0.0, 0.0024)), is_near)
	# The plate at the bays and the controls.
	var left: float = -PLATE + wide
	batch.box(Vector3(PLATE - left, tall, 0.003 + PLATE_DEEP), steel, Vector3((left + PLATE) / 2.0, 0.0, (0.003 - PLATE_DEEP) / 2.0), 0.0012 if is_near else 0.0, Vector3.ZERO, base)
	var bays: int = clampi(int(box.num("front_bays")), 0, 3)
	var area: Rect2 = Rect2(left + 0.004, -tall / 2.0 + 0.006, PLATE - left - 0.008, tall - 0.012)
	if bays > 0:
		var low: float = -tall / 2.0 + 0.007 + BAY.y / 2.0
		for bay: int in bays:
			_bay(batch, base * Transform3D(Basis.IDENTITY, Vector3(left + 0.007 + BAY.x / 2.0, low + float(bay) * (BAY.y + 0.002), 0.003)), is_near)
		# The controls are at the right of the bays, or above them if the plate is narrow.
		if area.size.x - BAY.x > 0.04:
			area = area.grow_side(SIDE_LEFT, -BAY.x - 0.008)
		else:
			var top: float = low - BAY.y / 2.0 + float(bays) * (BAY.y + 0.002) + 0.003
			area = Rect2(area.position.x, top, area.size.x, area.end.y - top)
	_controls(batch, base, area, light, name, is_near)


static func _handle(batch: WorldBatch, base: Transform3D, x: float, is_near: bool) -> void:
	var out: float = HANDLE - 0.0042
	var points: PackedVector3Array = PackedVector3Array([
		Vector3(x, -0.05, 0.002), Vector3(x, -0.05, out - 0.01), Vector3(x, -0.047, out - 0.003), Vector3(x, -0.04, out),
		Vector3(x, 0.04, out), Vector3(x, 0.047, out - 0.003), Vector3(x, 0.05, out - 0.01), Vector3(x, 0.05, 0.002)])
	batch.add(WorldKit.tube(points, 0.0042, 12 if is_near else 6, 0.004 if is_near else 0.012), PartModel.gray(), base)
	for y: float in [-0.05, 0.05]:
		batch.rod(0.0065, 0.002, PartModel.gray(), Vector3(x, y, 0.0034), Vector3(90.0, 0.0, 0.0), 16 if is_near else 8, base)


## A case on a table has two empty holes in each ear. In a rack, a screw is in each of them.
static func _ear_hole(batch: WorldBatch, at: Transform3D, is_near: bool) -> void:
	if is_near:
		batch.rod(0.0034, 0.0003, PartModel.soot(), Vector3.ZERO, Vector3.ZERO, 16, at)
	else:
		batch.rod(0.0045, 0.0022, PartModel.gray(), Vector3(0.0, 0.0011, 0.0), Vector3.ZERO, 8, at)


## Three rings of wire and two wires across them. The axis is the Y axis of `at`.
static func _guard(batch: WorldBatch, at: Transform3D, is_near: bool) -> void:
	var metal: Material = PartModel.wire() if is_near else PartModel.gray()
	for ring: float in [0.02, 0.034, 0.048]:
		var wire: PackedVector2Array = PackedVector2Array([Vector2(ring + 0.0009, 0.0006), Vector2(ring - 0.0009, 0.0006)])
		if is_near:
			wire = PackedVector2Array()
			for step: int in 7:
				wire.append(Vector2(ring + cos(TAU * float(step) / 6.0) * 0.0009, sin(TAU * float(step) / 6.0) * 0.0009))
		batch.add(WorldKit.lathe(wire, 36 if is_near else 14), metal, at)
	for turn: float in [45.0, 135.0]:
		batch.box(Vector3(0.112, 0.0016, 0.0016), metal, Vector3(0.0, -0.0004, 0.0), 0.0, Vector3(0.0, turn, 0.0), at)


## The cover of a bay with no device, with a groove and two holes for a finger.
static func _bay(batch: WorldBatch, at: Transform3D, is_near: bool) -> void:
	batch.box(Vector3(BAY.x, BAY.y, 0.0025), PartModel.plastic(), Vector3(0.0, 0.0, 0.00125), 0.0008 if is_near else 0.0, Vector3.ZERO, at)
	batch.box(Vector3(BAY.x - 0.012, 0.0008, 0.0002), PartModel.soot(), Vector3(0.0, -BAY.y / 2.0 + 0.008, 0.0026), 0.0, Vector3.ZERO, at)
	for side: float in [-1.0, 1.0]:
		batch.box(Vector3(0.0022, 0.013, 0.0002), PartModel.soot(), Vector3(side * (BAY.x / 2.0 - 0.006), 0.004, 0.0026), 0.0, Vector3.ZERO, at)


## The button, the two lights, the ports, the name, and a sheet of holes, in the area of
## the front that is left. A narrow area has them one below the other.
static func _controls(batch: WorldBatch, base: Transform3D, area: Rect2, light: Light, name: String, is_near: bool) -> void:
	var sides: int = 16 if is_near else 8
	var face: float = 0.003
	var top: float = area.end.y
	var x: float = area.position.x
	var middle: float = area.get_center().x
	var is_wide: bool = area.size.x > 0.08
	var button: Vector2 = Vector2(x + 0.016, top - 0.014) if is_wide else Vector2(middle, top - 0.014)
	batch.rod(0.0092, 0.0012, PartModel.plastic(), Vector3(button.x, button.y, face + 0.0006), Vector3(90.0, 0.0, 0.0), sides, base)
	batch.rod(0.0072, 0.003, PartModel.gray(), Vector3(button.x, button.y, face + 0.0015), Vector3(90.0, 0.0, 0.0), sides, base)
	var lights: Array[Vector2] = [button + Vector2(0.02, 0.005), button + Vector2(0.02, -0.005)]
	if not is_wide:
		lights = [button + Vector2(-0.006, -0.018), button + Vector2(0.006, -0.018)]
	for index: int in 2:
		batch.rod(0.0032, 0.0008, PartModel.plastic(), Vector3(lights[index].x, lights[index].y, face + 0.0004), Vector3(90.0, 0.0, 0.0), 10 if is_near else 6, base)
		batch.rod(0.0022, 0.0018, _lamp(index, light), Vector3(lights[index].x, lights[index].y, face + 0.0009), Vector3(90.0, 0.0, 0.0), 10 if is_near else 6, base)
	for port: int in 2:
		var at: Vector2 = button + (Vector2(0.038 + float(port) * 0.019, 0.0) if is_wide else Vector2(0.0, -0.031 - float(port) * 0.011))
		batch.box(Vector3(0.0145, 0.0072, 0.0006), PartModel.bright() if is_near else PartModel.gray(), Vector3(at.x, at.y, face + 0.0003), 0.0, Vector3.ZERO, base)
		batch.box(Vector3(0.0125, 0.0052, 0.0008), PartModel.soot(), Vector3(at.x, at.y, face + 0.0004), 0.0, Vector3.ZERO, base)
	# A label of paper with the name that the player gave.
	var line: float = top - (0.034 if is_wide else 0.071)
	if not name.is_empty():
		var room: float = minf(area.size.x - 0.004, 0.07)
		batch.box(Vector3(room, 0.013, 0.0003), PartModel.label(), Vector3(middle, line, face + 0.00015), 0.0, Vector3.ZERO, base)
		PartModel.add_print(batch, name, base * Transform3D(PartModel.ON_FACE, Vector3(middle, line, face + 0.0004)),
				minf(0.0075, room / (float(name.length()) * 0.85)))
	var vent: float = line - 0.01 - area.position.y
	if vent > 0.01:
		batch.box(Vector3(area.size.x - 0.006, vent, 0.0004), PartModel.mesh_sheet(), Vector3(middle, area.position.y + vent / 2.0, face + 0.0002), 0.0, Vector3.ZERO, base)


## The material of the light for the power (0) or for the drives (1). `WorldMats.lamp`
## makes a new material for each call, so this class keeps them.
static func _lamp(index: int, light: Light) -> StandardMaterial3D:
	# The drives of a PC with a fault do nothing.
	var is_on: bool = light == Light.GOOD or (light == Light.BAD and index == 0)
	var key: int = index * 3 + light if is_on else -1
	if not _lamps.has(key):
		_lamps[key] = WorldMats.lamp(_lamp_color(index, light), 2.4 if is_on else 0.0)
	return _lamps[key]


static func _lamp_color(index: int, light: Light) -> Color:
	if index == 1:
		return Color(0.15, 0.45, 1.0)
	return LampLook.of(Color(1.0, 0.1, 0.05), LampLook.BAD) if light == Light.BAD else LampLook.of(Color(0.15, 1.0, 0.3), LampLook.GOOD)


## Gives each light of now its color again, after the setting changed.
static func use_lamps() -> void:
	for key: int in _lamps:
		if key >= 0:
			_lamps[key].emission = _lamp_color(key / 3, key % 3 as Light)


# ------------------------------------------------------------------- the body

static func _body(batch: WorldBatch, pc: PcModel, is_near: bool) -> void:
	var box: Part = pc.part("case")
	var d: float = pc.depth
	var h: float = pc.height
	var w: float = pc.width
	var y0: float = pc.base_y
	var mid: float = y0 + h / 2.0
	var steel: Material = PartModel.steel()
	# The bottom of bright metal, the two sides, and the rear.
	batch.box(Vector3(d - PLATE_DEEP, h, T), PartModel.zinc(), Vector3(-PLATE_DEEP / 2.0, mid, -w / 2.0 + T / 2.0), 0.0004)
	for y: float in [y0 + T / 2.0, y0 + h - T / 2.0]:
		batch.box(Vector3(d - PLATE_DEEP, T, w), steel, Vector3(-PLATE_DEEP / 2.0, y, 0.0), 0.0004)
		# The folded edge at the top, on which the lid lies.
		batch.box(Vector3(d - 0.01, 0.009, T), steel, Vector3(-PLATE_DEEP / 2.0, y + signf(mid - y) * 0.0045, w / 2.0 - T / 2.0), 0.0004)
	batch.box(Vector3(T, h, w), steel, Vector3(-d / 2.0 + T / 2.0, mid, 0.0), 0.0004)
	batch.box(Vector3(0.009, h - 0.004, T), steel, Vector3(-d / 2.0 + 0.0045, mid, w / 2.0 - T / 2.0), 0.0004)
	batch.box(Vector3(0.009, h - 0.004, T), steel, Vector3(d / 2.0 - PLATE_DEEP - 0.0045, mid, w / 2.0 - T / 2.0), 0.0004)
	_rear(batch, pc, int(box.num("card_slots")))
	# The rails of the rack hold the case at its two sides.
	if is_near:
		for x: float in [-0.12, 0.0, 0.12]:
			for y: float in [y0, y0 + h]:
				PartModel.add_screw(batch, WorldBatch.place(Vector3(x, y, 0.0), Vector3(180.0 if y == y0 else 0.0, 0.0, 0.0)), 30.0)
	# The ports of the board go through the rear.
	if pc.part("motherboard") != null:
		var ports: Vector3 = pc.from_board(0.0, 82.0, 0.021)
		var gap: float = ports.x + d / 2.0 - T
		batch.box(Vector3(gap, 0.15, 0.036), PartModel.gray(), Vector3(ports.x - gap / 2.0, ports.y, ports.z), 0.0006)
	# The pins below the board.
	var board: Vector2 = PartSizes.BOARDS["ATX"]
	for x: float in [10.0, board.x / 2.0, board.x - 10.0]:
		for y: float in [10.0, board.y / 2.0, board.y - 10.0]:
			batch.rod(0.003, pc.board_z() + w / 2.0 - T, PartModel.bright(), pc.from_board(x, y, -(pc.board_z() + w / 2.0 - T) / 2.0),
					Vector3(90.0, 0.0, 0.0), 6)
	# The frame of each place for a drive.
	for drive: int in 2:
		var bay: Vector3 = pc.slot_center("storage", drive)
		var low: float = -w / 2.0 + T
		var deep: float = bay.z - 0.0035 - low
		for end: float in [-0.03, 0.03]:
			batch.box(Vector3(0.006, 0.096, deep), PartModel.gray(), Vector3(bay.x + end, bay.y, low + deep / 2.0), 0.0004)
	# The fans behind the front plate.
	for fan: int in _fans(box):
		PartModel.add_fan(batch, Transform3D(Basis(Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)),
				Vector3(d / 2.0 - PLATE_DEEP - 0.0128, mid + _fan_x(fan), 0.0)), 0.12, is_near)
		if not is_near:
			batch.add(WorldKit.fan_blades(7, 0.019, 0.0545, 0.006), PartModel.blade(),
					WorldBatch.place(Vector3(d / 2.0 - PLATE_DEEP - 0.0128, mid + _fan_x(fan), 0.0), Vector3(0.0, 90.0, 25.0)))


## The outer side of the rear: the ports of the board, the slots of the cards, the power
## supply, the socket of a second supply in the front, and two sheets of holes for the air.
static func _rear(batch: WorldBatch, pc: PcModel, slots: int) -> void:
	var x: float = -pc.depth / 2.0
	var low: float = pc.board_z()
	var ports: Vector3 = pc.from_board(0.0, 82.0)
	batch.box(Vector3(0.0006, 0.156, 0.044), PartModel.bright(), Vector3(x - 0.0003, ports.y, low + 0.021), 0.0)
	for row: int in 6:
		batch.box(Vector3(0.0008, 0.0145, 0.03 if row % 2 == 0 else 0.014), PartModel.soot(),
				Vector3(x - 0.0004, ports.y + 0.0575 - float(row) * 0.023, low + (0.0185 if row % 2 == 0 else 0.012)), 0.0)
	for side: float in [-0.042, 0.042]:
		batch.box(Vector3(0.0006, 0.076, 0.076), PartModel.mesh_sheet(), Vector3(x - 0.0003, ports.y + side, 0.0445), 0.0)
	# A cover for each slot of a card.
	var first: float = PartSizes.first_card_y(pc.board_or_usual()) + 4.0
	for slot: int in slots:
		var at: Vector3 = pc.from_board(0.0, first + float(slot) * PartSizes.SLOT_MM)
		if at.y - 0.009 < pc.floor_y():
			break
		batch.box(Vector3(0.0008, 0.0165, 0.112), PartModel.bright(), Vector3(x - 0.0004, at.y, low + 0.064), 0.0003)
		batch.box(Vector3(0.001, 0.0025, 0.08), PartModel.soot(), Vector3(x - 0.0006, at.y, low + 0.06), 0.0)
	# The back of the power supply shows in its opening.
	var supply: Vector3 = pc.slot_center("psu")
	batch.box(Vector3(0.0006, 0.08, 0.142), PartModel.gray(), Vector3(x - 0.0003, supply.y, supply.z), 0.0)
	batch.box(Vector3(0.0008, 0.068, 0.07), PartModel.mesh_sheet(), Vector3(x - 0.0004, supply.y, supply.z + 0.03), 0.0)
	batch.box(Vector3(0.0022, 0.03, 0.024), PartModel.plastic(), Vector3(x - 0.0011, supply.y - 0.008, supply.z - 0.04), 0.0005)
	batch.box(Vector3(0.0022, 0.012, 0.018), PartModel.plastic(), Vector3(x - 0.0011, supply.y + 0.024, supply.z - 0.04), 0.0005)
	if pc.slot_count("psu") > 1:
		batch.box(Vector3(0.0022, 0.03, 0.02), PartModel.plastic(), _second_socket(pc) - Vector3(0.0011, 0.0, 0.0), 0.0005)


## The lid: a sheet with a sheet of holes above the cards, a hollow for the hand, and
## three screws at the rear.
static func _lid(batch: WorldBatch, pc: PcModel) -> void:
	var d: float = pc.depth
	var mid: float = pc.base_y + pc.height / 2.0
	var top: float = pc.width / 2.0
	batch.box(Vector3(d - PLATE_DEEP - 0.0005, pc.height, 0.0008), PartModel.steel(), Vector3(-PLATE_DEEP / 2.0, mid, top + 0.0002), 0.0003)
	batch.box(Vector3(0.16, 0.12, 0.0002), PartModel.mesh_sheet(), Vector3(-d / 2.0 + 0.16, mid + 0.03, top + 0.0007), 0.0)
	batch.box(Vector3(0.022, 0.09, 0.0002), PartModel.print_ink(), Vector3(-d / 2.0 + 0.035, mid, top + 0.0007), 0.0)
	batch.box(Vector3(0.0015, pc.height - 0.02, 0.0002), PartModel.soot(), Vector3(d / 2.0 - 0.06, mid, top + 0.0007), 0.0)
	for y: float in [-0.19, 0.0, 0.19]:
		PartModel.tally["thumb_screw"] = PartModel.tally.get("thumb_screw", 0) + 1
		batch.rod(0.0045, 0.007, PartModel.bright(), Vector3(-d / 2.0 - 0.0035, mid + y, top - 0.007), Vector3(0.0, 0.0, 90.0), 12)


## The socket at the rear for a second supply, which has its back at the front of the case.
static func _second_socket(pc: PcModel) -> Vector3:
	return Vector3(-pc.depth / 2.0, pc.slot_center("psu").y, pc.width / 2.0 - 0.0145)


# ------------------------------------------------------------------- the cables

## The cables of a PC in a rack case. The supply is at the side of the board, so the
## cables go along the bottom, and the cables of the cards go over their tops.
static func add_cables(batch: WorldBatch, pc: PcModel, board: Part, is_near: bool = true) -> void:
	var size: Vector2 = PartSizes.size_mm(board, PartSizes.View.FREE)
	var socket: Vector2 = PartSizes.socket(board)
	var sleeve: Material = PartModel.sleeve()
	var ground: float = -pc.width / 2.0 + T
	# The lane of the cables is between the board and the drives. A very wide board has no lane there.
	var edge: float = pc.from_board(size.x, 0.0).x
	var lane: float = minf(edge + 0.014, pc.slot_center("storage", 0).x - 0.035 - 0.03)
	var low: float = ground + 0.0045 if lane > edge + 0.008 else pc.board_z() + 0.011
	# The wide cable of the board.
	var plug_y: float = socket.y + 12.0
	batch.box(Vector3(0.0105, 0.053, 0.011), PartModel.plastic(), pc.from_board(size.x - 8.0, plug_y, 0.0185), 0.001)
	var wires: int = 4 if is_near else 1
	var wide: float = 0.0036 if is_near else 0.0075
	for wire: int in wires:
		var step: float = float(wire) - float(wires - 1) / 2.0
		var start: Vector3 = pc.from_board(size.x - 8.0, plug_y + step * 10.0, 0.022)
		var end: Vector3 = _supply_plug(pc, 6)
		var x: float = lane + 0.012 + step * 0.0045 * (1.0 if is_near else 0.0)
		var z: float = low + (0.0042 if wire % 2 == 1 else 0.0) + (0.004 if not is_near else 0.0)
		batch.add(WorldKit.tube(PackedVector3Array([
			start, start + Vector3(0.008, -0.002, 0.012), Vector3(x, start.y - 0.02, start.z + 0.004), Vector3(x, start.y - 0.036, z + 0.012), Vector3(x, start.y - 0.05, z + 0.001),
			Vector3(x, end.y + 0.075, z + 0.0005), Vector3(x - 0.004, end.y + 0.05, z + 0.006), Vector3(maxf(end.x + 0.04, x - 0.05), end.y + 0.012, lerpf(z, end.z, 0.5)),
			end + Vector3(0.022, step * 0.003, step * 0.003), end + Vector3(0.0, step * 0.003, step * 0.003),
		]), wide, 6, 0.015), sleeve)
	# The cable of the processor goes along the side of the case and then along the same lane.
	batch.box(Vector3(0.019, 0.0105, 0.011), PartModel.plastic(), pc.from_board(45.0, 7.0, 0.0185), 0.001)
	wires = 2 if is_near else 1
	wide = 0.0032 if is_near else 0.0048
	for wire: int in wires:
		var step: float = float(wire) - float(wires - 1) / 2.0
		var start: Vector3 = pc.from_board(45.0 + step * 8.0, 7.0, 0.022)
		var end: Vector3 = _supply_plug(pc, 4)
		var top: float = pc.from_board(0.0, -2.5).y
		var x: float = lane - 0.004 + step * 0.0064
		var z: float = pc.board_z() + 0.009 + step * 0.0064
		batch.add(WorldKit.tube(PackedVector3Array([
			start, start + Vector3(0.004, 0.004, 0.012), Vector3(start.x + 0.03, top, z + 0.004), Vector3(start.x + 0.06, top, z),
			Vector3(x - 0.014, top, z), Vector3(x, top - 0.016, low + 0.006), Vector3(x, top - 0.04, low + 0.001), Vector3(x, end.y + 0.07, low + 0.001),
			Vector3(x - 0.004, end.y + 0.045, low + 0.007),
			Vector3(maxf(end.x + 0.036, x - 0.05), end.y + 0.01, lerpf(low, end.z, 0.5)), end + Vector3(0.02, step * 0.0066, 0.0), end + Vector3(0.0, step * 0.0066, 0.0),
		]), wide, 5, 0.015), sleeve)
	# The cable of each card goes over the cards that are nearer to the supply. Two supplies
	# feed the cards in turn.
	var cards: Array[Part] = pc.build.parts_in("gpu")
	var supplies: int = maxi(pc.build.parts_in("psu").size(), 1)
	for index: int in cards.size():
		PartModel.tally["card_cable"] = PartModel.tally.get("card_cable", 0) + 1
		var length: float = PartSizes.size_mm(cards[index], PartSizes.View.INSTALLED).x
		var at: Vector2 = PartSizes.card_slot(board, index)
		var plug: Vector3 = pc.from_board(at.x + length * 0.8, at.y + 6.0, 0.12)
		batch.box(Vector3(0.019, 0.0105, 0.012), PartModel.plastic(), plug + Vector3(0.0, -0.004, 0.006), 0.001)
		var from: int = index % supplies
		@warning_ignore("integer_division")
		var end: Vector3 = _supply_plug(pc, index / supplies % 4, from)
		# The plugs of the second supply look to the rear.
		var out: float = 0.03 if from == 0 else -0.03
		var over: float = minf(plug.z + 0.023, pc.width / 2.0 - 0.009)
		# The cables lie side by side, so the cable of the first card is not on the plug of the next one.
		var shift: float = 0.026 * float(cards.size() - 1 - index)
		for wire: int in wires:
			var step: float = float(wire) - float(wires - 1) / 2.0
			var move: Vector3 = Vector3(step * 0.0068, 0.0, 0.0)
			var down: float = pc.floor_y() - 0.004
			batch.add(WorldKit.tube(PackedVector3Array([
				plug + move + Vector3(0.0, -0.004, 0.01), plug + move + Vector3(shift * 0.2, -0.007, over - plug.z - 0.003),
				Vector3(plug.x + shift + move.x, plug.y - 0.028, over), Vector3(plug.x + shift + move.x, minf(plug.y - 0.04, down + 0.012), over),
				Vector3(lerpf(plug.x + shift, end.x + out, 0.5) + move.x, down - 0.02, lerpf(over, end.z, 0.3)),
				end + Vector3(out, step * 0.0066, (over - end.z) * 0.12), end + Vector3(0.0, step * 0.0066, 0.0),
			]), wide, 5, 0.015), sleeve)
	if supplies > 1:
		# The cable from the socket at the rear goes over the two supplies to the back of the second one.
		var socket_at: Vector3 = _second_socket(pc) + Vector3(T, 0.0, 0.0)
		var place: AABB = pc.slot_box("psu", 1)
		var back: Vector3 = Vector3(place.end.x, socket_at.y, place.get_center().z + 0.037)
		var points: PackedVector3Array = PackedVector3Array()
		# Equal steps, because the tube bends too far beside a step that is much longer.
		for step: int in 13:
			points.append(socket_at.lerp(Vector3(back.x - 0.02, socket_at.y, socket_at.z), float(step) / 12.0))
		points.append_array([Vector3(back.x + 0.01, socket_at.y, socket_at.z - 0.008), back + Vector3(0.014, 0.0, 0.012), back + Vector3(0.008, 0.0, 0.0), back])
		batch.add(WorldKit.tube(points, 0.004, 6 if is_near else 5, 0.015), sleeve)
	# The thin cable of each drive goes to a port at the edge of the board.
	var data: StandardMaterial3D = WorldMats.paint(Color(0.32, 0.05, 0.04), 0.6, 0.0, 8.0, 0.2, 60.0)
	for index: int in mini(pc.build.parts_in("storage").size(), 2):
		PartModel.tally["drive_cable"] = PartModel.tally.get("drive_cable", 0) + 1
		var drive: Vector3 = pc.slot_center("storage", index) + Vector3(0.008, -0.05, -0.001)
		var port: Vector3 = pc.from_board(size.x - 2.0, size.y - 100.0 + float(index) * 21.0, 0.0035)
		var over: float = maxf(low, pc.board_z()) + 0.012
		batch.add(WorldKit.tube(PackedVector3Array([
			drive, drive + Vector3(0.0, -0.006, 0.001), drive + Vector3(-0.012, -0.0075, 0.003), Vector3(drive.x - 0.045, drive.y - 0.012, over),
			Vector3(port.x + 0.02, port.y, over), port + Vector3(0.008, 0.0, 0.003), port,
		]), 0.0024, 5, 0.012), data)
	# The thin wires of the front go behind the drives to the lower corner of the board.
	var colors: Array[Color] = [Color(0.4, 0.05, 0.04), Color(0.4, 0.4, 0.38), Color(0.05, 0.16, 0.4)]
	var front: float = pc.depth / 2.0 - 0.0325
	var under: float = pc.slot_center("storage", 1).y - 0.064
	for index: int in 3:
		var move: float = float(index) * 0.003
		var pin: Vector3 = pc.from_board(size.x - 29.0 + move * 1000.0, size.y - 12.0, 0.006)
		batch.add(WorldKit.tube(PackedVector3Array([
			Vector3(pc.depth / 2.0 - PLATE_DEEP, pc.base_y + pc.height - 0.018, 0.045 - move), Vector3(front, pc.base_y + pc.height - 0.018, 0.03 - move),
			Vector3(front, pc.base_y + pc.height - 0.018, ground + 0.03), Vector3(front, pc.base_y + pc.height - 0.021, ground + 0.014 + move),
			Vector3(front, pc.base_y + pc.height - 0.03, ground + 0.006 + move),
			Vector3(front, pc.base_y + pc.height - 0.05, ground + 0.004 + move * 0.7), Vector3(front, under + 0.02, ground + 0.004 + move * 0.7),
			Vector3(front - 0.03, under - move, ground + 0.004), Vector3(lane + 0.03, pin.y - 0.008 - move, ground + 0.0055),
			pin + Vector3(0.016, -0.004, 0.012), pin,
		]), 0.0011, 3, 0.02), WorldMats.paint(colors[index], 0.5))


## The place of one cable at the front of the power supply. A strong supply has eight
## plugs in two rows, and a weak one has three fixed cables.
static func _supply_plug(pc: PcModel, index: int, number: int = 0) -> Vector3:
	if number > 0:
		# The second supply is the first one with its back to the front of the case.
		var second: Part = pc.build.parts_in("psu")[number]
		return pc.supply_place(second, number) * pc.supply_place(second).affine_inverse() * _plug_of(pc, second, index)
	return _plug_of(pc, pc.part("psu"), index)


## The same for this supply at the first place.
static func _plug_of(pc: PcModel, supply: Part, index: int) -> Vector3:
	var box: AABB = pc.slot_box("psu")
	var middle: Vector3 = box.get_center()
	var front: float = box.position.x + (PartSizes.supply_depth(supply) if supply != null else 160.0) / 1000.0
	if supply != null and supply.num("capacity_w") < 650.0:
		return Vector3(front + 0.058, middle.y + 0.034, middle.z + 0.036 - 0.04 * float(index % 3))
	@warning_ignore("integer_division")
	return Vector3(front - 0.004, middle.y + (0.017 if index < 4 else -0.015), middle.z + 0.046 - 0.03 * float(index % 4))
