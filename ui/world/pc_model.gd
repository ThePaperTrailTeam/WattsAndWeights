class_name PcModel
extends Node3D
## One PC in 3D, from the real sizes of its parts. The front of the case is +X, the open
## side is +Z, and the PC stands on Y = 0. The places come from `PartSizes`, so the 3D PC
## and the 2D pictures agree.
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
## The rotors, if `with_rotors` is true, and their turns in one second.
var rotors: Dictionary[Node3D, float] = {}

var _has_meshes: bool = false
var _batch: WorldBatch
var _step: int = 0
## The mesh of each build that a PC showed, by the ids of its parts. Two PCs with the same
## parts use one mesh.
static var _meshes: Dictionary[String, ArrayMesh] = {}


func _process(delta: float) -> void:
	for rotor: Node3D in rotors:
		rotor.rotate_object_local(Vector3.BACK, rotors[rotor] * (0.4 + load) * TAU * delta)


## Shows this build. A build with no case has the size of a usual case.
func set_build(new_build: PcBuild) -> void:
	build = new_build
	var box: Part = part("case")
	if box != null:
		var size: Vector2 = PartSizes.size_mm(box, PartArt.View.FREE)
		depth = size.x / 1000.0
		height = size.y / 1000.0
		width = clampf((box.num("cooler_max_mm") + 42.0) / 1000.0, 0.19, 0.25)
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
	return Vector3(depth, Y0 + height, width)


## The surface of the plate that holds the board, and of the board itself.
func tray_z() -> float:
	return -width / 2.0 + 0.022


func board_z() -> float:
	return tray_z() + 0.0095


## A point of the side view of `PartSizes`, in millimeters from the top left of the case.
func from_case(x_mm: float, y_mm: float, z: float) -> Vector3:
	return Vector3(x_mm / 1000.0 - depth / 2.0, Y0 + height - y_mm / 1000.0, z)


## A point on the board, in millimeters from its top left. `lift` is above the board.
func from_board(x_mm: float, y_mm: float, lift: float = 0.0) -> Vector3:
	return from_case(PartSizes.BOARD_AT.x + x_mm, PartSizes.BOARD_AT.y + y_mm, board_z() + lift)


## The top of the cover of the power supply.
func floor_y() -> float:
	return Y0 + PartSizes.BASEMENT / 1000.0


## The middle of one place for a part, in the space of this PC.
func slot_center(slot: String, index: int = 0) -> Vector3:
	var board: Part = part("motherboard")
	match slot:
		"motherboard":
			var size: Vector2 = PartSizes.size_mm(board, PartArt.View.FREE) if board != null else PartSizes.BOARDS["ATX"]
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
				var length: float = PartSizes.size_mm(card, PartArt.View.INSTALLED).x if card != null else 240.0
				return from_board(at.x + length / 2.0, at.y + 18.0, 0.062)
		"storage":
			return Vector3(depth / 2.0 - 0.07, Y0 + height - 0.15 - float(index) * 0.12, tray_z() + 0.006)
		"psu":
			return Vector3(-depth / 2.0 + 0.1, Y0 + PartSizes.BASEMENT / 2000.0, 0.0)
	return Vector3(0.0, Y0 + height / 2.0, 0.0)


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
	return Vector3(-depth / 2.0 + T + 0.013, Y0 + height - 0.095, 0.02)


## The small light of the board: it is on when the PC has power.
func lamp_point() -> Vector3:
	var board: Part = part("motherboard")
	var size: Vector2 = PartSizes.size_mm(board, PartArt.View.FREE) if board != null else PartSizes.BOARDS["ATX"]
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
