class_name HallLayout
extends RefCounted
## The places of all things in the 3D hall and in its control room, in meters, and the cameras. All functions
## are static and need no mesh, so a test and the click areas use the same numbers as the picture. The back
## wall of the hall is Z = 0, the floor is Y = 0, and the camera of the hall looks to -Z. The control room is
## behind the back wall, and a window is between the two rooms.

const ROOM: AABB = AABB(Vector3(-4.5, 0.0, 0.0), Vector3(9.0, 3.9, 11.0))
const CONTROL: AABB = AABB(Vector3(0.55, 0.0, -3.4), Vector3(4.6, 2.6, 3.28))
## The window of the control room: its left side, its low side, and its size, as the hall sees it.
const WINDOW: Rect2 = Rect2(1.85, 1.0, 2.0, 1.25)
## The height of the steel plates at the foot of the walls.
const BAND: float = 0.66
const CAMERA_AT: Vector3 = Vector3(0.35, 1.62, 6.7)
const CAMERA_TO: Vector3 = Vector3(-0.12, 1.4, 0.8)
const FOV: float = 50.0
const WIDE: float = 16.0 / 9.0
const CONTROL_AT: Vector3 = Vector3(3.4, 1.62, -2.75)
const CONTROL_TO: Vector3 = Vector3(2.8, 1.2, 0.3)
const CONTROL_FOV: float = 58.0

## The racks stand in one row in front of the back wall, and they look at the camera.
const RACKS: int = 8
const RACK_STEP: float = 0.66
const RACK_X: float = -3.66
const RACK_FRONT: float = 1.95
## A server takes 4 units, and three units between two servers have plates. The place 0 is the lowest one.
const PLACES: int = 4
const FIRST_UNIT: int = 5
const PLACE_STEP: int = 7
const SWITCH_UNIT: int = 36
const SERVER_DEEP: float = 0.74

## The long desk of the control room. The person sits at -Z and looks through the window.
const DESK: Vector3 = Vector3(2.9, 0.745, 0.72)
const DESK_AT: Vector3 = Vector3(2.85, 0.0, -0.52)
const MONITOR_AT: Vector3 = Vector3(2.35, 0.745, -0.44)
const MONITOR_TURN: float = 188.0
const SEAT_AT: Vector3 = Vector3(2.5, 0.0, -1.3)
const SEAT_TURN: float = 24.0

## The workbench stands at the right wall, and it has the size of the one in the garage. A point of the
## garage bench plus this way is the point of the bench of the hall.
const BENCH_WAY: Vector3 = Vector3(2.32, 0.0, 0.2)

## The old cart for fish boxes stands below the window. Now it holds an open server.
const CART: AABB = AABB(Vector3(1.72, 0.0, 0.42), Vector3(1.2, 0.82, 0.66))

## The two large coolers of the cold store hang below the ceiling.
const COOLERS: int = 2
const COOLER: Vector3 = Vector3(2.5, 0.62, 0.62)
const COOLER_X: Array[float] = [-2.75, 2.75]
const COOLER_Y: float = 3.4
const COOLER_Z: float = 0.42

## The tubes of the ceiling: the middles of their rows. They are parallel to the side walls.
const TUBE_X: Array[float] = [-2.35, 0.0, 2.35]
const TUBE_Z: Array[float] = [3.1, 6.0, 8.9]
const TUBE_LONG: float = 1.5

## The gutter in the floor goes from wall to wall in front of the racks. It ends in a trap at the right.
const DRAIN_Z: float = 2.86
const DRAIN_WIDE: float = 0.24
const DRAIN_TO: float = 3.0

## The main breaker box, and the emergency lamp above it: the middle of its back.
const BREAKER: AABB = AABB(Vector3(3.97, 1.43, 0.0), Vector3(0.48, 0.5, 0.1))
## The generator stands between the cart and the bench, and the pump of the water cooling beside the last rack.
const GENERATOR: AABB = AABB(Vector3(3.02, 0.0, 0.1), Vector3(0.62, 0.94, 1.25))
const PUMP: AABB = AABB(Vector3(1.32, 0.0, 1.16), Vector3(0.36, 0.98, 0.46))
const EMERGENCY_AT: Vector3 = Vector3(4.2, 2.3, 0.0)

## The door of the cold store is in the wall behind the camera, and the window of the control room shows it:
## the middle of its low edge, and its size.
const DOOR_AT: Vector3 = Vector3(-1.6, 0.0, 11.0)
const DOOR: Vector2 = Vector2(2.1, 2.55)

## A person who comes in for the first time stands here, and looks to the same point as the camera of the hall.
const FIRST_AT: Vector3 = Vector3(-1.3, 1.62, 10.3)

## The mat at the way to the office: its middle, its size, and its turn.
const MAT_AT: Vector3 = Vector3(2.05, 0.0, 2.3)
const MAT: Vector2 = Vector2(0.9, 0.55)
const MAT_TURN: float = -8.0

const STILLS: Array[String] = ["hall", "computer", "control", "hall_1", "hall_2", "hall_3", "hall_4", "hall_5", "hall_6", "hall_7", "hall_8", "workshop"]
## The things that the player clicks in the view of the hall.
const SPOTS: Array[String] = ["hall_1", "hall_2", "hall_3", "hall_4", "hall_5", "hall_6", "hall_7", "hall_8", "workshop", "breaker", "control", "office"]
## The things that the player clicks in the control room.
const CONTROL_SPOTS: Array[String] = ["computer", "hall"]


## The number of the rack of a view, from 0, or -1.
static func rack_of(view: String) -> int:
	return view.trim_prefix("hall_").to_int() - 1 if view.begins_with("hall_") else -1


static func rack_x(rack: int) -> float:
	return RACK_X + float(rack) * RACK_STEP


static func rack_box(rack: int) -> AABB:
	var size: Vector3 = OfficeLayout.RACK
	return AABB(Vector3(rack_x(rack) - size.x / 2.0, 0.0, RACK_FRONT - size.z), size)


## The place of a thing in a rack: the middle of the low edge of its front plate. It looks to +Z.
static func unit_place(rack: int, unit: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(rack_x(rack), OfficeLayout.unit_y(unit), RACK_FRONT))


static func server_unit(place: int) -> int:
	return FIRST_UNIT + place * PLACE_STEP


static func server_place(rack: int, place: int) -> Transform3D:
	return unit_place(rack, server_unit(place))


## The middle of the front of a server. It is the origin of `RackModel.front_mesh`.
static func server_front(rack: int, place: int) -> Transform3D:
	return server_place(rack, place) * Transform3D(Basis.IDENTITY, Vector3(0.0, OfficeLayout.pc_size().y / 2.0, -OfficeLayout.PC_BACK))


static func server_box(rack: int, place: int) -> AABB:
	var size: Vector3 = Vector3(OfficeLayout.PLATE, OfficeLayout.pc_size().y, SERVER_DEEP)
	return AABB(server_place(rack, place).origin - Vector3(size.x / 2.0, 0.0, size.z), size)


static func desk_box() -> AABB:
	return AABB(DESK_AT - Vector3(DESK.x / 2.0, 0.0, DESK.z / 2.0), DESK)


static func monitor_place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(MONITOR_TURN)), MONITOR_AT)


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
	return AABB(Vector3(COOLER_X[index], COOLER_Y, COOLER_Z) - COOLER / 2.0, COOLER)


static func mat_place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(MAT_TURN)), MAT_AT)


## The camera of one view of `STILLS`. `aspect` is the width of the view divided by its height.
static func view(name: String, aspect: float = 16.0 / 9.0) -> Transform3D:
	var at: Vector3 = CAMERA_AT
	var to: Vector3 = CAMERA_TO
	var rack: int = rack_of(name)
	if rack >= 0:
		# The rack is at the left of the middle, so that a paper has room at the right.
		at = Vector3(rack_x(rack) + 0.42, 1.2, RACK_FRONT + 2.0)
		to = Vector3(rack_x(rack) + 0.26, 0.98, RACK_FRONT)
	elif name == "control":
		at = CONTROL_AT
		to = CONTROL_TO
	elif name == "computer":
		# The system fills the glass at the same place of the screen as in the garage.
		return monitor_place() * GarageLayout.monitor_place().affine_inverse() * GarageLayout.view(name)
	elif name == "workshop":
		return BenchLayout.eye(aspect).translated(BENCH_WAY)
	return Transform3D.IDENTITY.translated(at).looking_at(to, Vector3.UP)


static func view_fov(name: String, aspect: float = 16.0 / 9.0) -> float:
	if rack_of(name) >= 0:
		return 48.0
	match name:
		"control":
			return CONTROL_FOV
		"computer":
			return GarageLayout.view_fov(name, aspect)
		"workshop":
			return BenchLayout.fov(aspect)
	if aspect >= WIDE:
		return FOV
	# A narrow window sees the full width of the hall, with more of the floor and of the ceiling.
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV) / 2.0) * WIDE / maxf(aspect, 1.0)))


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


## The front side of a box, so that the areas of two boxes in a row do not overlap.
static func _front_of(box: AABB) -> AABB:
	return AABB(Vector3(box.position.x, box.position.y, box.end.z), Vector3(box.size.x, box.size.y, 0.0))


## The box of one thing that the player clicks in the view of the hall or in that of the control room.
static func spot(name: String) -> AABB:
	if rack_of(name) >= 0:
		return _front_of(rack_box(rack_of(name)))
	match name:
		"computer":
			return monitor_place() * AABB(Vector3(-0.24, 0.0, -0.18), Vector3(0.48, 0.46, 0.42))
		"control", "hall":
			return AABB(Vector3(WINDOW.position.x, WINDOW.position.y, 0.0), Vector3(WINDOW.size.x, WINDOW.size.y, 0.0))
		"workshop":
			# The camera sees only the end of the bench that is near the back wall.
			var bench: AABB = bench_box()
			return AABB(bench.position + Vector3(0.0, 0.2, 0.0), Vector3(bench.size.x, 0.75, 1.2))
		"breaker":
			return BREAKER
	return AABB()


## The click area of one thing: the part of its box that the picture shows.
static func spot_rect(name: String, size: Vector2) -> Rect2:
	var frame: Rect2 = Rect2(Vector2.ZERO, size)
	if name == "office":
		var out: Rect2 = Rect2(project("hall", MAT_AT, size), Vector2.ZERO)
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			out = out.expand(project("hall", mat_place() * Vector3(corner.x * MAT.x, 0.0, corner.y * MAT.y), size))
		return out.intersection(frame)
	return box_rect("control" if CONTROL_SPOTS.has(name) else "hall", spot(name), size).intersection(frame)


## The click area of one place in the view of its rack.
static func cell_rect(rack: int, place: int, size: Vector2) -> Rect2:
	return box_rect("hall_%d" % (rack + 1), _front_of(server_box(rack, place)), size)
