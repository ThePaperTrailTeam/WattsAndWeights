class_name OfficeLayout
extends RefCounted
## The places of all things in the 3D office, in meters, and the cameras. All functions
## are static and need no mesh, so a test and the click areas use the same numbers as the
## picture. The back wall is Z = 0, the floor is Y = 0, and the camera looks to -Z.

const ROOM: AABB = AABB(Vector3(-3.4, 0.0, 0.0), Vector3(6.8, 2.7, 6.2))
## The window in the back wall: its left side, its low side, and its size.
const WINDOW: Rect2 = Rect2(-2.75, 1.05, 1.5, 1.15)
## The height of the dark paint of the walls, and of the rail above it.
const BAND: float = 0.95
const CAMERA_AT: Vector3 = Vector3(1.75, 1.62, 6.0)
const CAMERA_TO: Vector3 = Vector3(-0.42, 1.12, 0.9)
const FOV: float = 47.0

## The racks stand in one row in front of the back wall. `RACK_X` has their middles, and all
## fronts are at `RACK_FRONT`.
const RACKS: int = 3
const RACK: Vector3 = Vector3(0.6, 2.0, 0.86)
const RACK_X: Array[float] = [-0.42, 0.3, 1.02]
const RACK_FRONT: float = 1.02
## One unit of a rack, and the height of the lowest unit.
const UNIT: float = 0.04445
const UNIT_FROM: float = 0.12
## The width of a front plate. It is 19 inches.
const PLATE: float = 0.4826
## A PC takes 4 units, and one unit between two PCs stays free. The place 0 is the lowest one.
const PC_PLACES: int = 6
const PC_UNITS: int = 4
const PC_DEEP: float = 0.66
## The rear side of the two ears of a PC is this far behind the front of the rack.
const PC_BACK: float = 0.002
const FIRST_PC_UNIT: int = 5
const PC_STEP: int = 5
const UPS_UNIT: int = 1
const UPS_UNITS: int = 3
const SWITCH_UNIT: int = 37

## A desk: its width, the height of its top, and its depth. The person sits at +Z.
const DESK: Vector3 = Vector3(1.4, 0.745, 0.7)
## The desk of the player is 0. The other two are for the people who come later.
const DESKS: int = 3
const DESK_AT: Array[Vector3] = [Vector3(-3.03, 0.0, 1.6), Vector3(-3.03, 0.0, 3.45), Vector3(2.12, 0.0, 0.4)]
const DESK_TURN: Array[float] = [90.0, 90.0, 0.0]
## The monitor on a desk, in the space of the desk, and its turn.
const MONITOR_AT: Vector3 = Vector3(0.12, 0.745, -0.1)
const MONITOR_TURN: float = -18.0

## The workbench has the size of the one in the garage, so the workshop of the game fits on it. A point of
## the garage bench plus this way is the point of the office bench.
const BENCH_WAY: Vector3 = Vector3(1.214, 0.0, 1.05)

## The cooling units hang on the back wall, below the ceiling.
const COOLERS: int = 3
const COOLER: Vector3 = Vector3(0.9, 0.29, 0.22)
const COOLER_X: Array[float] = [0.0, 1.05, 2.1]
const COOLER_Y: float = 2.4

## The ceiling has square panels, and some of them are lamps.
const PANEL: float = 0.6
const LAMP_COLUMNS: Array[int] = [3, 7]
const LAMP_ROWS: Array[int] = [3, 6, 9]

## The main breaker box, and the emergency lamp above it: the middle of its back.
const BREAKER: AABB = AABB(Vector3(2.66, 1.43, 0.0), Vector3(0.48, 0.5, 0.1))
const EMERGENCY_AT: Vector3 = Vector3(3.14, 2.24, 0.0)

## The chair of the dentist: the middle of its foot, and its turn.
const DENTIST_AT: Vector3 = Vector3(1.05, 0.0, 2.45)
const DENTIST_TURN: float = 38.0

## The door to the garage is behind the camera. Its mat lies at the low edge of the view: the middle of the
## mat, its size, and its turn.
const MAT_AT: Vector3 = Vector3(0.2, 0.0, 3.06)
const MAT: Vector2 = Vector2(0.78, 0.48)
const MAT_TURN: float = 23.0

const STILLS: Array[String] = ["office", "computer", "rack_1", "rack_2", "rack_3", "workshop"]
## The things that the player clicks in the view of the office.
const SPOTS: Array[String] = ["computer", "rack_1", "rack_2", "rack_3", "workshop", "breaker", "garage"]


## The number of the rack of a view, from 0, or -1.
static func rack_of(view: String) -> int:
	return view.trim_prefix("rack_").to_int() - 1 if view.begins_with("rack_") else -1


## The height of the low side of one unit.
static func unit_y(unit: int) -> float:
	return UNIT_FROM + float(unit) * UNIT


static func rack_box(rack: int) -> AABB:
	return AABB(Vector3(RACK_X[rack] - RACK.x / 2.0, 0.0, RACK_FRONT - RACK.z), RACK)


## The place of a thing in a rack: the middle of the low edge of its front plate. It looks to +Z.
static func unit_place(rack: int, unit: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(RACK_X[rack], unit_y(unit), RACK_FRONT))


static func pc_unit(place: int) -> int:
	return FIRST_PC_UNIT + place * PC_STEP


static func pc_place(rack: int, place: int) -> Transform3D:
	return unit_place(rack, pc_unit(place))


static func pc_size() -> Vector3:
	return Vector3(PLATE, UNIT * float(PC_UNITS), PC_DEEP)


## The middle of the front of a PC. It is the origin of `RackModel.front_mesh`.
static func pc_front(rack: int, place: int) -> Transform3D:
	return pc_place(rack, place) * Transform3D(Basis.IDENTITY, Vector3(0.0, UNIT * float(PC_UNITS) / 2.0, -PC_BACK))


static func pc_box(rack: int, place: int) -> AABB:
	var size: Vector3 = pc_size()
	return AABB(pc_place(rack, place).origin - Vector3(size.x / 2.0, 0.0, size.z), size)


static func desk_place(desk: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(DESK_TURN[desk])), DESK_AT[desk])


static func desk_box(desk: int) -> AABB:
	return desk_place(desk) * AABB(Vector3(-DESK.x / 2.0, 0.0, -DESK.z / 2.0), DESK)


## The place of the chair of a desk on the floor, with its turn. The seat looks at the desk.
static func seat_place(desk: int) -> Transform3D:
	var turn: float = [-156.0, 158.0, -142.0][desk]
	return desk_place(desk) * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3([0.12, -0.08, 0.1][desk], 0.0, [0.8, 0.76, 0.78][desk]))


static func monitor_place(desk: int = 0) -> Transform3D:
	return desk_place(desk) * Transform3D(Basis(Vector3.UP, deg_to_rad(MONITOR_TURN if desk < 2 else 14.0)), MONITOR_AT)


## The four corners of the glass of the monitor: top left, top right, bottom right, bottom left.
static func glass_corners() -> PackedVector3Array:
	var base: Transform3D = monitor_place()
	var half: Vector2 = GarageLayout.GLASS / 2.0
	var out: PackedVector3Array = PackedVector3Array()
	for corner: Vector2 in [Vector2(-half.x, half.y), half, Vector2(half.x, -half.y), -half]:
		out.append(base * (GarageLayout.GLASS_AT + Vector3(corner.x, corner.y, 0.0)))
	return out


static func bench_box() -> AABB:
	return AABB(GarageLayout.BENCH.position + BENCH_WAY, GarageLayout.BENCH.size)


static func cooler_box(index: int) -> AABB:
	return AABB(Vector3(COOLER_X[index] - COOLER.x / 2.0, COOLER_Y - COOLER.y / 2.0, 0.0), COOLER)


static func panel_at(column: int, row: int) -> Vector3:
	return Vector3(ROOM.position.x - 0.2 + (float(column) + 0.5) * PANEL, ROOM.end.y, (float(row) + 0.5) * PANEL)


## The camera of one view of `STILLS`. `aspect` is the width of the view divided by its height.
static func view(name: String, aspect: float = 16.0 / 9.0) -> Transform3D:
	var at: Vector3 = CAMERA_AT
	var to: Vector3 = CAMERA_TO
	var rack: int = rack_of(name)
	if rack >= 0:
		# The rack is at the left of the middle, so that a paper has room at the right.
		at = Vector3(RACK_X[rack] + 0.42, 1.24, RACK_FRONT + 2.0)
		to = Vector3(RACK_X[rack] + 0.26, 1.0, RACK_FRONT)
	elif name == "computer":
		# The system fills the glass at the same place of the screen as in the garage.
		return monitor_place() * GarageLayout.monitor_place().affine_inverse() * GarageLayout.view(name)
	elif name == "workshop":
		return BenchLayout.eye(aspect).translated(BENCH_WAY)
	return Transform3D.IDENTITY.translated(at).looking_at(to, Vector3.UP)


static func view_fov(name: String, aspect: float = 16.0 / 9.0) -> float:
	if rack_of(name) >= 0:
		return 48.0
	if name == "computer":
		return GarageLayout.view_fov(name, aspect)
	if name == "workshop":
		return BenchLayout.fov(aspect)
	return GarageLayout.narrow_fov(FOV, GarageLayout.WIDE, aspect)


## The place of a point of the room in a view of this size, in pixels.
static func project(name: String, point: Vector3, size: Vector2) -> Vector2:
	var aspect: float = size.x / maxf(size.y, 1.0)
	return GarageLayout.project_from(view(name, aspect), view_fov(name, aspect), point, size)


## The rectangle around a box in a view.
static func box_rect(name: String, box: AABB, size: Vector2) -> Rect2:
	var out: Rect2 = Rect2(project(name, box.position, size), Vector2.ZERO)
	for index: int in range(1, 8):
		out = out.expand(project(name, box.get_endpoint(index), size))
	return out


## The front of a rack: a flat box at its front, so that the areas of two racks do not overlap.
static func _front_box(rack: int) -> AABB:
	var box: AABB = rack_box(rack)
	return AABB(Vector3(box.position.x, box.position.y, box.end.z), Vector3(box.size.x, box.size.y, 0.0))


## The box of one thing that the player clicks in the view of the office.
static func spot(name: String) -> AABB:
	if rack_of(name) >= 0:
		return _front_box(rack_of(name))
	if name == "computer":
		var desk: AABB = desk_box(0)
		return AABB(desk.position + Vector3(0.0, 0.4, 0.0), Vector3(desk.size.x, 0.85, desk.size.z))
	if name == "workshop":
		var bench: AABB = bench_box()
		return AABB(bench.position + Vector3(0.0, 0.2, 0.0), Vector3(bench.size.x, 0.95, bench.size.z))
	if name == "breaker":
		return BREAKER
	return AABB()


static func mat_place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(MAT_TURN)), MAT_AT)


## The click area of one thing: the part of its box that the picture of the office shows.
static func spot_rect(name: String, size: Vector2) -> Rect2:
	if name == "garage":
		var out: Rect2 = Rect2(project("office", MAT_AT, size), Vector2.ZERO)
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			out = out.expand(project("office", mat_place() * Vector3(corner.x * MAT.x, 0.0, corner.y * MAT.y), size))
		return out.intersection(Rect2(Vector2.ZERO, size))
	return box_rect("office", spot(name), size).intersection(Rect2(Vector2.ZERO, size))


## The click area of one PC place in the view of its rack.
static func cell_rect(rack: int, place: int, size: Vector2) -> Rect2:
	var box: AABB = pc_box(rack, place)
	return box_rect("rack_%d" % (rack + 1), AABB(Vector3(box.position.x, box.position.y, box.end.z), Vector3(box.size.x, box.size.y, 0.0)), size)
