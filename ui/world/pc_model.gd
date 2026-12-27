class_name PcModel
extends Node3D
## One PC in 3D, from the real sizes of its parts. The front of the case is +X, the open
## side is +Z, and the PC stands on Y = 0. The places come from `PartSizes`, so the 3D PC
## and the 2D pictures agree.
##
## A rack case has the same axes as it lies on a bench: its front is +X, and its lid is
## +Z, which is up in a rack. Its two ears are wider than its body, so the body is above Y = 0.
##
## The sizes and the places work with no mesh. `make_meshes` builds the shapes, and a
## scene calls it only when it draws.

## The bottom of the body above the floor, and the thickness of a panel.
const Y0: float = 0.014
const T: float = 0.004
const FAN_RADIUS: float = 0.055

var build: PcBuild
var is_on: bool = false
var load: float = 0.0
## True if the fans have blades of their own. A still picture draws the blades in 2D.
var with_rotors: bool = false
## The size of the body: from the back to the front, the height, and from the closed side
## to the open side.
var depth: float = 0.411
var height: float = 0.451
var width: float = 0.212
## The bottom of the body above Y = 0: the feet of a tower, or one ear of a rack case.
var base_y: float = Y0
## The rotors, if `with_rotors` is true, and their turns in one second.
var rotors: Dictionary[Node3D, float] = {}

var _has_meshes: bool = false
## The case that gave the sizes, or null for a usual tower.
var _box_part: Part
var _batch: WorldBatch
var _step: int = 0
## The mesh of each build that a PC showed, by the ids of its parts. Two PCs with the same
## parts use one mesh.
static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _usual_board: Part


func _process(delta: float) -> void:
	for rotor: Node3D in rotors:
		rotor.rotate_object_local(Vector3.BACK, rotors[rotor] * (0.4 + load) * TAU * delta)


## Shows this build. A build with no case has the size of a usual case.
func set_build(new_build: PcBuild) -> void:
	build = new_build
	var box: Part = part("case")
	if box != null:
		var size: Vector2 = PartSizes.size_mm(box, PartSizes.View.FREE)
		depth = size.x / 1000.0
		height = size.y / 1000.0
		width = clampf((box.num("cooler_max_mm") + 42.0) / 1000.0, 0.19, 0.25)
		base_y = Y0
		_box_part = box
		if box.is_rack():
			# A small gap to the next PC in the rack.
			width = box.num("rack_units") * PartSizes.RACK_UNIT / 1000.0 - 0.001
			base_y = (PartSizes.RACK_FRONT - PartSizes.RACK_BODY) / 2000.0
	_batch = null
	if _has_meshes:
		_has_meshes = false
		make_meshes()


func set_running(new_is_on: bool, new_load: float) -> void:
	is_on = new_is_on
	load = new_load
	set_process(is_on and not rotors.is_empty())


## The first part of one type, or null.
func part(slot: String) -> Part:
	if build == null:
		return null
	var parts: Array[Part] = build.parts_in(slot)
	return null if parts.is_empty() else parts[0]


func size_m() -> Vector3:
	return Vector3(depth, base_y + height + (base_y if is_rack() else 0.0), width)


## True if the sizes are the ones of a rack case.
func is_rack() -> bool:
	return _box_part != null and _box_part.is_rack()


## The surface of the plate that holds the board, and of the board itself.
func tray_z() -> float:
	# The board of a rack case is on short pins on the bottom sheet.
	return -width / 2.0 + (0.0055 if is_rack() else 0.022)


func board_z() -> float:
	return tray_z() + 0.0095


## A point of the side view of `PartSizes`, in millimeters from the top left of the case.
func from_case(x_mm: float, y_mm: float, z: float) -> Vector3:
	return Vector3(x_mm / 1000.0 - depth / 2.0, base_y + height - y_mm / 1000.0, z)


## A point on the board, in millimeters from its top left. `lift` is above the board.
func from_board(x_mm: float, y_mm: float, lift: float = 0.0) -> Vector3:
	var at: Vector2 = PartSizes.board_at(_box_part)
	return from_case(at.x + x_mm, at.y + y_mm, board_z() + lift)


## The top of the cover of the power supply, or the side of the supply in a rack case.
func floor_y() -> float:
	if is_rack():
		return base_y + PartSizes.RACK_SUPPLY / 1000.0
	return Y0 + PartSizes.BASEMENT / 1000.0


## The middle of one place for a part, in the space of this PC.
func slot_center(slot: String, index: int = 0) -> Vector3:
	var board: Part = part("motherboard")
	match slot:
		"motherboard":
			var size: Vector2 = PartSizes.size_mm(board, PartSizes.View.FREE) if board != null else PartSizes.BOARDS["ATX"]
			return from_board(size.x / 2.0, size.y / 2.0)
		"cpu", "cooler":
			var socket: Vector2 = PartSizes.socket(board) if board != null else Vector2(97.0, 88.0)
			return from_board(socket.x, socket.y, 0.02 if slot == "cpu" else 0.08)
		"memory":
			if board != null:
				var place: Rect2 = PartSizes.memory_slot(board, index)
				return from_board(place.get_center().x, place.get_center().y, 0.02)
		"gpu":
			if board != null:
				var at: Vector2 = PartSizes.card_slot(board, index)
				var card: Part = build.parts_in("gpu")[index] if index < build.parts_in("gpu").size() else null
				var length: float = PartSizes.size_mm(card, PartSizes.View.INSTALLED).x if card != null else 240.0
				return from_board(at.x + length / 2.0, at.y + 18.0, 0.062)
		"storage":
			if is_rack():
				# On the bottom sheet, between the board and the fans of the front.
				return Vector3(depth / 2.0 - 0.071, base_y + height - 0.066 - float(index) * 0.11, tray_z() + 0.006)
			return Vector3(depth / 2.0 - 0.07, Y0 + height - 0.15 - float(index) * 0.12, tray_z() + 0.006)
		"psu":
			if is_rack():
				return slot_box("psu", index).get_center()
			return Vector3(-depth / 2.0 + 0.1, Y0 + PartSizes.BASEMENT / 2000.0, 0.0)
	return Vector3(0.0, base_y + height / 2.0, 0.0)


## The number of places of one slot: the memory slots and the card places of the board,
## two drives, the power supplies of the case, and one of each other part.
func slot_count(slot: String) -> int:
	match slot:
		"memory":
			return PartSizes.memory_count(_board())
		"gpu":
			return maxi(PartSizes.card_count(_board()), 1)
		"storage":
			return 2
		"psu":
			return build.supply_places() if build != null and part("case") != null else 1
	return 1 if PcBuild.SLOTS.has(slot) else 0


## The box of one place for a part, in the space of this PC. It has room for the part
## that the place holds, or for a usual part if the place is empty.
func slot_box(slot: String, index: int = 0) -> AABB:
	var board: Part = _board()
	var low: float = board_z()
	match slot:
		"case":
			return AABB(Vector3(-depth / 2.0, 0.0, -width / 2.0), size_m())
		"motherboard":
			var size: Vector2 = PartSizes.size_mm(board, PartSizes.View.FREE)
			return _box(from_board(0.0, 0.0), from_board(size.x, size.y), tray_z(), low + 0.012)
		"cpu":
			# The place is the socket with its frame, so that it is large enough to click.
			var chip: Rect2 = PartSizes.cpu_place(board).grow(7.0)
			return _box(from_board(chip.position.x, chip.position.y), from_board(chip.end.x, chip.end.y), low, low + 0.012)
		"cooler":
			var cooler: Part = part("cooler")
			var high: float = clampf(cooler.num("height_mm"), 40.0, 190.0) / 1000.0 if cooler != null else 0.15
			var socket: Vector2 = PartSizes.socket(board)
			var half: float = 62.0
			var area: Rect2 = Rect2(socket - Vector2(half, half), Vector2(half, half) * 2.0)
			# The box is lower than the cooler, so that its area does not cover the parts at its side.
			return _box(from_board(area.position.x, area.position.y), from_board(area.end.x, area.end.y), low, low + minf(high, 0.06))
		"memory":
			var stick: Rect2 = PartSizes.memory_slot(board, clampi(index, 0, slot_count("memory") - 1))
			return _box(from_board(stick.position.x, stick.position.y), from_board(stick.end.x, stick.end.y), low, low + 0.034)
		"gpu":
			var at: Vector2 = PartSizes.card_slot(board, index)
			var cards: Array[Part] = build.parts_in("gpu") if build != null else ([] as Array[Part])
			var length: float = PartSizes.size_mm(cards[index], PartSizes.View.INSTALLED).x if index < cards.size() else 250.0
			return _box(from_board(at.x, at.y), from_board(at.x + length, at.y + PartSizes.CARD_PITCH - 3.0), low, low + 0.05)
		"storage":
			var middle: Vector3 = slot_center("storage", index)
			return AABB(middle - Vector3(0.035, 0.05, 0.004), Vector3(0.07, 0.1, 0.012))
		"psu":
			if is_rack():
				var back: float = -depth / 2.0 + 0.003
				if index > 0:
					back = depth / 2.0 - PartSizes.FRONT_SUPPLY_GAP / 1000.0 - 0.165
				return AABB(Vector3(back, base_y + 0.0065, -width / 2.0 + 0.0035), Vector3(0.165, PartSizes.SUPPLY_HIGH / 1000.0, 0.15))
			return AABB(Vector3(-depth / 2.0 + 0.014, Y0 + 0.008, -width / 2.0 + 0.01), Vector3(0.165, PartSizes.SUPPLY_HIGH / 1000.0, width - 0.03))
	return AABB()


## The way from the space of one power supply to the space of this PC. Its fan looks down, or
## to the side of a rack case. The back of the first supply is at the rear of the case. The
## back of a second one is at the front, so the plugs of the two look to each other.
func supply_place(supply: Part, index: int = 0) -> Transform3D:
	var middle: Vector3 = slot_box("psu", index).get_center()
	var more: float = (PartSizes.supply_depth(supply) / 1000.0 - 0.165) / 2.0
	if index == 0:
		return Transform3D(Basis(Vector3.RIGHT, PI), middle + Vector3(more, 0.0, 0.0))
	return Transform3D(Basis(Vector3.BACK, PI), middle - Vector3(more, 0.0, 0.0))


## The board of the build, or a usual board if the build has none.
func board_or_usual() -> Part:
	return _board()


func _board() -> Part:
	var board: Part = part("motherboard")
	if board != null:
		return board
	if _usual_board == null:
		_usual_board = Part.from_dict({"id": "usual_board", "type": "motherboard", "specs": {"form": "ATX", "memory_slots": 4, "pcie_slots": 2}})
	return _usual_board


## The box between two corners of the side view and two heights above the closed side.
func _box(a: Vector3, b: Vector3, from_z: float, to_z: float) -> AABB:
	var low: Vector3 = Vector3(minf(a.x, b.x), minf(a.y, b.y), from_z)
	return AABB(low, Vector3(maxf(a.x, b.x), maxf(a.y, b.y), to_z) - low)


## True if the cooler is a tower: its fan looks to the front of the case.
func has_tower() -> bool:
	var cooler: Part = part("cooler")
	return cooler != null and cooler.num("height_mm") >= 100.0


## The fans whose blades turn in the picture: the fan of the cooler. For each fan: its
## middle, and a basis with the two radius directions (x, y) and the axis (z). The fan at
## the rear is behind the cooler, so its blades are a part of the still shape.
func fan_discs() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var cooler: Part = part("cooler")
	if cooler != null and part("motherboard") != null:
		var middle: Vector3 = slot_center("cooler")
		if has_tower():
			var high: float = clampf(cooler.num("height_mm"), 100.0, 190.0) / 1000.0
			out.append(Transform3D(Basis(Vector3.BACK * FAN_RADIUS, Vector3.UP * FAN_RADIUS, Vector3.RIGHT),
					Vector3(middle.x + 0.039, middle.y, board_z() + high - 0.06)))
		else:
			var high: float = clampf(cooler.num("height_mm"), 40.0, 100.0) / 1000.0
			out.append(Transform3D(Basis(Vector3.RIGHT * 0.045, Vector3.UP * 0.045, Vector3.BACK),
					Vector3(middle.x, middle.y, board_z() + high - 0.004)))
	return out


func rear_fan() -> Vector3:
	return Vector3(-depth / 2.0 + T + 0.013, base_y + height - 0.095, 0.02)


## The small light of the board: it is on when the PC has power.
func lamp_point() -> Vector3:
	var board: Part = part("motherboard")
	var size: Vector2 = PartSizes.size_mm(board, PartSizes.View.FREE) if board != null else PartSizes.BOARDS["ATX"]
	return from_board(size.x - 19.0, size.y - 15.0, 0.001)


## The ids of all parts of the build, in the order of the slots.
func build_key() -> String:
	var ids: PackedStringArray = PackedStringArray()
	if build != null:
		for item: Part in build.all_parts():
			ids.append(item.id)
	return "/".join(ids)


func has_meshes() -> bool:
	return _has_meshes


## True if the mesh of this build exists, so that `make_meshes` costs almost nothing.
func is_cheap() -> bool:
	return _meshes.has(build_key())


## Builds the shapes of the PC at once. One mesh holds all parts.
func make_meshes() -> void:
	while not _has_meshes and build != null:
		work_step()


## Builds one group of the shapes. A scene calls this one time in a frame, until
## `has_meshes` is true.
func work_step() -> void:
	if _has_meshes or build == null:
		return
	var key: String = build_key()
	if not _meshes.has(key):
		if _batch == null:
			_batch = WorldBatch.new()
			_step = 0
		PartModel.add_step(_batch, self, _step)
		_step += 1
		if _step < PartModel.STEPS:
			return
		if _meshes.size() > 40:
			_meshes.clear()
		_meshes[key] = _batch.commit()
		_batch = null
	_has_meshes = true
	for child: Node in get_children():
		remove_child(child)
		child.free()
	rotors.clear()
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = _meshes[key]
	add_child(body)
	if with_rotors:
		for disc: Transform3D in fan_discs():
			var rotor: MeshInstance3D = MeshInstance3D.new()
			rotor.mesh = WorldKit.fan_blades(7, 0.018, disc.basis.x.length() * 0.98, 0.006)
			rotor.material_override = PartModel.blade()
			rotor.transform = Transform3D(Basis(disc.basis.x.normalized(), disc.basis.y.normalized(), disc.basis.z), disc.origin)
			add_child(rotor)
			rotors[rotor] = 1.5
	set_process(is_on and not rotors.is_empty())
