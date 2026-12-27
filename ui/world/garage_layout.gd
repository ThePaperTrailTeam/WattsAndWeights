class_name GarageLayout
extends RefCounted
## The places of all things in the 3D garage, in meters, and the camera. All functions are
## static and need no mesh, so a test and the click areas use the same numbers as the
## picture. The back wall is Z = 0, the floor is Y = 0, and the camera looks to -Z.

const ROOM: AABB = AABB(Vector3(-2.15, 0.0, 0.0), Vector3(4.3, 2.75, 5.4))
const CAMERA_AT: Vector3 = Vector3(0.55, 1.5, 4.6)
const CAMERA_TO: Vector3 = Vector3(0.0, 1.17, 0.3)
## The angle of the camera from the top to the bottom of the picture.
const FOV: float = 38.0

## The desk stands along the left wall, and the monitor looks into the room.
const DESK: AABB = AABB(Vector3(-2.13, 0.0, 0.16), Vector3(0.58, 0.832, 1.33))
const MONITOR_AT: Vector3 = Vector3(-1.93, 0.832, 0.78)
const MONITOR_TURN: float = 66.0
## The glass of the monitor is a flat rectangle: its middle from the foot of the monitor,
## and its size. The picture of the system sits on it.
const GLASS_AT: Vector3 = Vector3(0.0, 0.272, 0.2012)
const GLASS: Vector2 = Vector2(0.32, 0.24)
## At the place `computer`, the glass has this part of the height of the view.
const GLASS_PART: float = 0.92
## The angle of the camera at the place `computer` in a wide view.
const COMPUTER_FOV: float = 30.0
## The width of a view divided by its height at which the glass and the paper together just fill the width.
const COMPUTER_WIDE: float = 1.6
## The sticky note is a paper on the frame of the monitor, at the right of the glass: its
## width and its height, and the gap between the glass and the paper. The paper hangs
## over the outer edge of the frame.
const NOTE: Vector2 = Vector2(0.07, 0.07)
const NOTE_GAP: float = 0.004
## The lower edge of the paper lifts from the frame by this much, and the corner at the
## bottom right by this much more.
const NOTE_LIFT: float = 0.005
const NOTE_CURL: float = 0.003
## The strip of tape that holds the top edge of the paper: its length and its width.
const NOTE_TAPE: Vector2 = Vector2(0.044, 0.016)
## The middle of the strip along the top edge of the paper, from 0 to 1, and its turn in degrees.
const NOTE_TAPE_AT: float = 0.34
const NOTE_TAPE_TURN: float = -4.0
## The window in the back wall: its left side, its low side, and its size.
const WINDOW: Rect2 = Rect2(-1.5, 1.38, 0.74, 0.74)
const BREAKER: AABB = AABB(Vector3(-2.05, 1.42, 0.0), Vector3(0.36, 0.5, 0.1))
const SECOND_BREAKER: AABB = AABB(Vector3(-2.02, 1.97, 0.0), Vector3(0.3, 0.4, 0.09))
const RACK: AABB = AABB(Vector3(-0.72, 0.0, 0.04), Vector3(2.08, 2.06, 0.54))
## The top side of the two shelves with PCs, and of the shelf above them.
const SHELVES: Array[float] = [1.2, 0.42]
const TOP_SHELF: float = 1.9
const COLUMNS: int = 4
const PC_TURN: float = -28.0
## The workbench stands along the right wall.
const BENCH: AABB = AABB(Vector3(1.4, 0.0, 0.1), Vector3(0.74, 0.9, 2.0))
const AC: AABB = AABB(Vector3(-1.34, 0.0, 0.1), Vector3(0.38, 0.74, 0.34))
## The box fan stands behind the seat of the desk, and it blows at the rack.
const BOX_FAN: AABB = AABB(Vector3(-1.26, 0.0, 0.62), Vector3(0.5, 0.56, 0.16))
const BOX_FAN_TURN: float = 152.0
const RACK_FANS_AT: Vector3 = Vector3(0.32, 2.1, 0.5)
## The clock hangs on the back wall, above the pegboard.
const CLOCK_AT: Vector3 = Vector3(1.77, 2.26, 0.035)
const CLOCK_RADIUS: float = 0.15
## The tape with the name of a PC on the front of its shelf: its width and its height.
const TAPE: Vector2 = Vector2(0.3, 0.06)
## The things that the player clicks.
const SPOTS: Array[String] = ["computer", "rack", "workshop", "breaker"]
const EQUIPMENT: Array[String] = [
	"garage_fan", "garage_vent", "garage_rackfans", "garage_ac", "garage_circuit", "garage_switch", NetLayout.SECOND_ID,
]
## The things of the desk that the player can buy.
const DESK_ITEMS: Array[String] = ["desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor"]
## The places where the camera can stand: the full garage, and near each of the three things.
const VIEWS: Array[String] = ["garage", "computer", "rack", "workshop"]


static func camera() -> Transform3D:
	return Transform3D.IDENTITY.translated(CAMERA_AT).looking_at(CAMERA_TO, Vector3.UP)


## The point that the camera of one place looks at.
static func view_target(name: String) -> Vector3:
	match name:
		"computer":
			# The camera looks at the middle of the glass and the paper together, so that
			# the paper has room in a narrow window.
			return monitor_place() * (GLASS_AT + Vector3((NOTE.x + NOTE_GAP) / 2.0, 0.0, 0.0))
		"rack":
			return Vector3(RACK.get_center().x, 1.02, RACK.end.z)
		"workshop":
			return BenchLayout.target()
	return CAMERA_TO


## The camera of one place of `VIEWS`. Near the computer, the monitor fills most of the
## view. Near the rack, the camera is in front of it. Near the workshop, it looks down at
## the top of the bench.
static func view(name: String) -> Transform3D:
	var to: Vector3 = view_target(name)
	var at: Vector3 = CAMERA_AT
	match name:
		"computer":
			# The camera looks straight at the glass, so the glass is a rectangle in the view.
			at = to + monitor_place().basis.z * (GLASS.y / 2.0 / (tan(deg_to_rad(COMPUTER_FOV) / 2.0) * GLASS_PART))
		"rack":
			at = Vector3(to.x, 1.12, 3.1)
		"workshop":
			return BenchLayout.eye()
	return Transform3D.IDENTITY.translated(at).looking_at(to, Vector3.UP)


## The angle of the camera of one place, from the top to the bottom of the picture. `aspect` is the width of
## the view divided by its height.
static func view_fov(name: String, aspect: float = 16.0 / 9.0) -> float:
	match name:
		"computer":
			if aspect >= COMPUTER_WIDE:
				return COMPUTER_FOV
			# A narrow window shows the full width of the glass and of the paper, with more wall and more desk.
			return rad_to_deg(2.0 * atan(tan(deg_to_rad(COMPUTER_FOV) / 2.0) * COMPUTER_WIDE / maxf(aspect, 0.5)))
		"rack":
			return 44.0
		"workshop":
			return BenchLayout.fov()
	return FOV


## The width of a view of this size divided by its height.
static func aspect_of(size: Vector2) -> float:
	return size.x / maxf(size.y, 1.0)


## The part of the picture of the garage that fills the view at one place, from 0 to 1.
## The garage is the full picture. A push to the rack or to the workshop goes to a smaller
## part around the thing. The part has the shape of the view.
static func push_window(place: String, size: Vector2) -> Rect2:
	var zoom: float = 1.0
	match place:
		"rack":
			zoom = 1.45
		"workshop":
			zoom = 1.8
		_:
			return Rect2(0.0, 0.0, 1.0, 1.0)
	var middle: Vector2 = project(view_target(place), size) / size
	var part: Vector2 = Vector2(1.0, 1.0) / zoom
	return Rect2(Vector2(clampf(middle.x - part.x / 2.0, 0.0, 1.0 - part.x), clampf(middle.y - part.y / 2.0, 0.0, 1.0 - part.y)), part)


## The camera that sees a part of the picture of the garage: it stands where the camera
## of the garage stands, and it looks at the middle of the part.
static func window_eye(window: Rect2, size: Vector2) -> Transform3D:
	var eye: Transform3D = camera()
	var half: float = tan(deg_to_rad(FOV) / 2.0)
	var middle: Vector2 = window.get_center() - Vector2(0.5, 0.5)
	var way: Vector3 = eye.basis * Vector3(middle.x * 2.0 * half * size.x / maxf(size.y, 1.0), -middle.y * 2.0 * half, -1.0)
	return Transform3D.IDENTITY.translated(eye.origin).looking_at(eye.origin + way, Vector3.UP)


## The angle of the camera that sees a part of the picture of the garage.
static func window_fov(window: Rect2) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV) / 2.0) * window.size.y))


## The glass of the monitor in the view of the place `computer`, in whole pixels. It has
## the shape 4:3, and its sides are level.
static func glass_rect(size: Vector2) -> Rect2:
	var eye: Transform3D = view("computer")
	var fov: float = view_fov("computer", aspect_of(size))
	var corners: PackedVector3Array = glass_corners()
	var top_left: Vector2 = project_from(eye, fov, corners[0], size)
	var low_right: Vector2 = project_from(eye, fov, corners[2], size)
	return Rect2(top_left.round(), (low_right - top_left).round())


## A point of the paper of the sticky note, in the space of the monitor. `u` goes from
## the left edge (0) to the right edge (1), and `v` from the top edge (0) to the bottom
## edge (1). The top of the paper is flat on the frame, where the tape holds it. The
## lower part lifts from the frame, and the corner at the bottom right lifts a little more.
static func note_local(u: float, v: float) -> Vector3:
	var left: float = GLASS_AT.x + GLASS.x / 2.0 + NOTE_GAP
	var top: float = GLASS_AT.y + GLASS.y / 2.0 - 0.012
	var bend: float = smoothstep(0.22, 1.0, v)
	var lift: float = NOTE_LIFT * bend * bend + NOTE_CURL * pow(clampf(u * v, 0.0, 1.0), 3.0)
	return Vector3(left + NOTE.x * u, top - NOTE.y * v, GLASS_AT.z - 0.0003 + lift)


## A point of the paper of the sticky note in the room. See `note_local`.
static func note_point(u: float, v: float) -> Vector3:
	return monitor_place() * note_local(u, v)


## The place of the strip of tape of the sticky note, in the space of the monitor. Half of the strip is on
## the paper, and half is on the frame.
static func note_tape_place() -> Transform3D:
	var middle: Vector3 = note_local(NOTE_TAPE_AT, 0.0) + Vector3(0.0, 0.001, 0.0005)
	return Transform3D(Basis(Vector3.BACK, deg_to_rad(NOTE_TAPE_TURN)), middle)


## The four corners of the strip of tape, in the space of the monitor.
static func note_tape_corners() -> PackedVector3Array:
	var half: Vector2 = NOTE_TAPE / 2.0
	var base: Transform3D = note_tape_place()
	return PackedVector3Array([base * Vector3(-half.x, half.y, 0.0), base * Vector3(half.x, half.y, 0.0),
			base * Vector3(half.x, -half.y, 0.0), base * Vector3(-half.x, -half.y, 0.0)])


## The part of the height of the paper of the sticky note that the tape covers, from 0 to 1.
static func note_tape_part() -> float:
	var low: float = INF
	for corner: Vector3 in note_tape_corners():
		low = minf(low, corner.y)
	return (note_local(0.0, 0.0).y - low) / NOTE.y


## The four corners of the paper of the sticky note in the room: top left, top right,
## bottom right, bottom left.
static func note_corners() -> PackedVector3Array:
	return PackedVector3Array([note_point(0.0, 0.0), note_point(1.0, 0.0), note_point(1.0, 1.0), note_point(0.0, 1.0)])


## The paper of the sticky note in the view of the place `computer`, in whole pixels. No
## other place has a note, so each other name gives an empty rectangle.
static func note_rect(place: String, size: Vector2) -> Rect2:
	if place != "computer":
		return Rect2()
	var corners: PackedVector3Array = note_corners()
	var fov: float = view_fov(place, aspect_of(size))
	var top_left: Vector2 = project_from(view(place), fov, corners[0], size)
	var low_right: Vector2 = project_from(view(place), fov, corners[2], size)
	return Rect2(top_left.round(), (low_right - top_left).round())


## True if a camera can show a thing at a point: the point is in front of the camera,
## and not far outside of the picture. A point that is near the plane of the camera and
## far to its side has a place in the picture that is wrong by much, so a thing there
## must not draw. `reach` is how far outside of the picture a point can be, in half
## heights of the picture.
static func in_view(eye: Transform3D, fov: float, aspect: float, point: Vector3, reach: float = 3.0) -> bool:
	var local: Vector3 = eye.affine_inverse() * point
	var deep: float = -local.z
	if deep <= 0.35:
		return false
	var half: float = tan(deg_to_rad(fov) / 2.0) * deep * reach
	return absf(local.y) <= half and absf(local.x) <= half * maxf(aspect, 1.0)


## The place of a point of the room in the picture of one camera, in pixels.
static func project_from(eye: Transform3D, fov: float, point: Vector3, size: Vector2) -> Vector2:
	var local: Vector3 = eye.affine_inverse() * point
	var focal: float = size.y / 2.0 / tan(deg_to_rad(fov) / 2.0)
	var deep: float = maxf(-local.z, 0.01)
	return Vector2(size.x / 2.0 + local.x / deep * focal, size.y / 2.0 - local.y / deep * focal)


## The place of a point of the room in a picture of the garage of this size, in pixels.
static func project(point: Vector3, size: Vector2) -> Vector2:
	return project_from(camera(), FOV, point, size)


## The rectangle around a box of the room in the picture.
static func box_rect(box: AABB, size: Vector2, base: Transform3D = Transform3D.IDENTITY) -> Rect2:
	var out: Rect2 = Rect2()
	for index: int in 8:
		var at: Vector2 = project(base * box.get_endpoint(index), size)
		out = Rect2(at, Vector2.ZERO) if index == 0 else out.expand(at)
	return out


static func place_count() -> int:
	return COLUMNS * SHELVES.size()


## The place of the PC with this index: it stands on its shelf, turned a little to the
## camera. Index 0 is the top left place.
static func pc_place(index: int) -> Transform3D:
	var safe: int = clampi(index, 0, place_count() - 1)
	var cell: float = (RACK.size.x - 0.08) / float(COLUMNS)
	var x: float = RACK.position.x + 0.04 + cell * (float(safe % COLUMNS) + 0.5)
	@warning_ignore("integer_division")
	var y: float = SHELVES[safe / COLUMNS]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(PC_TURN)), Vector3(x, y, RACK.position.z + 0.27))


## The middle of the tape with the name of the PC at one place, on the front of its shelf.
static func tape_place(index: int) -> Vector3:
	var place: Vector3 = pc_place(index).origin
	return Vector3(place.x, place.y - 0.042, RACK.end.z - 0.005)


## The place of one small light of a PC of this size, in the space of the PC. The lights
## 0, 1, and 2 are a row on the top bar of the open side, from the front. The light 3 is
## at the other end of that bar.
static func pc_light(body: Vector3, slot: int) -> Vector3:
	if slot >= 3:
		return Vector3(-body.x / 2.0 + 0.05, body.y - 0.016, body.z / 2.0 + 0.002)
	return Vector3(body.x / 2.0 - 0.05 - float(slot) * 0.045, body.y - 0.016, body.z / 2.0 + 0.002)


## The place of a light of the breaker box: `warn` or `trip`.
static func breaker_lamp(kind: String) -> Vector3:
	return BREAKER.position + BREAKER.size * Vector3(0.6 if kind == "warn" else 0.84, 0.9, 1.0)


## The box of the PC at one place, for a PC of this size (depth, height, width).
static func pc_rect(index: int, body: Vector3, size: Vector2) -> Rect2:
	return box_rect(AABB(Vector3(-body.x / 2.0, 0.0, -body.z / 2.0), body), size, pc_place(index))


## The click area of one place of the rack: the PC and the tag below its shelf. The areas
## of two places never overlap.
static func cell_rect(index: int, size: Vector2) -> Rect2:
	var safe: int = clampi(index, 0, place_count() - 1)
	var cell: float = (RACK.size.x - 0.08) / float(COLUMNS)
	var x: float = RACK.position.x + 0.04 + cell * float(safe % COLUMNS)
	@warning_ignore("integer_division")
	var is_top: bool = safe / COLUMNS == 0
	var low: float = (SHELVES[0] - 0.32) if is_top else (SHELVES[1] - 0.26)
	var high: float = (SHELVES[0] + 0.5) if is_top else (SHELVES[0] - 0.32)
	# All sides come from one height and all ends from one line, so that the areas make a
	# grid and two of them only touch.
	var middle: float = RACK.get_center().x
	var left: float = project(Vector3(x, SHELVES[1], RACK.end.z), size).x
	var right: float = project(Vector3(x + cell, SHELVES[1], RACK.end.z), size).x
	var top: float = project(Vector3(middle, high, RACK.end.z), size).y
	var bottom: float = project(Vector3(middle, low, RACK.end.z), size).y
	return Rect2(left, top, right - left, bottom - top)


## The box of one thing that the player clicks.
static func spot(name: String) -> AABB:
	match name:
		"computer":
			return AABB(DESK.position + Vector3(0.0, 0.25, 0.0), Vector3(DESK.size.x, 1.05, DESK.size.z))
		"rack":
			return RACK
		"workshop":
			# The part of the bench at the wall, so that the area is not in front of the rack.
			return AABB(Vector3(BENCH.end.x - 0.58, 0.25, BENCH.position.z), Vector3(0.58, 0.95, BENCH.size.z))
		"breaker":
			return BREAKER
	return AABB()


## The click area of one thing: the part of its box that the picture shows. It is never
## smaller than a finger needs.
static func spot_rect(name: String, size: Vector2) -> Rect2:
	var area: Rect2 = box_rect(spot(name), size).intersection(Rect2(Vector2.ZERO, size))
	var least: Vector2 = Vector2(48.0, 48.0)
	if area.size.x < least.x or area.size.y < least.y:
		var grown: Vector2 = Vector2(maxf(area.size.x, least.x), maxf(area.size.y, least.y))
		area = Rect2(area.get_center() - grown / 2.0, grown)
	return area


## The place and the turn of the monitor.
static func monitor_place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(MONITOR_TURN)), MONITOR_AT)


## The place of a thing on the desk, for a person in front of the monitor: to the right,
## up from the top of the desk, and to the person.
static func desk_place(right: float, to_person: float, turn: float = 0.0) -> Transform3D:
	var seat: Transform3D = monitor_place()
	seat.origin.y = DESK.end.y
	return seat * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(right, 0.0, to_person))


## The place of a thing on the desk, along the desk from the monitor (to the camera is
## more) and out from the middle of the desk into the room.
static func desk_spot(along: float, out: float, turn: float = 90.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(DESK.get_center().x + out, DESK.end.y, MONITOR_AT.z + along))


## The camera that looks at the PC of one place of the rack from near: it is in front of
## the open side, at the height of the middle of the PC. `body` is the size of the PC.
static func near_eye(index: int, body: Vector3) -> Transform3D:
	var place: Transform3D = pc_place(index)
	var middle: Vector3 = place * Vector3(0.0, body.y / 2.0, 0.0)
	var at: Vector3 = middle + place.basis.z * 1.0 + place.basis.x * 0.12 + Vector3(0.0, 0.06, 0.0)
	return Transform3D.IDENTITY.translated(at).looking_at(middle, Vector3.UP)


## The place of the seat on the floor: where the person of the computer sits.
static func seat_place() -> Transform3D:
	var eye: Vector3 = view("computer").origin
	return Transform3D(Basis(Vector3.UP, deg_to_rad(MONITOR_TURN + 180.0)), Vector3(eye.x + 0.06, 0.0, eye.z + 0.1))


## The place of the light of the monitor for a message that waits: on its edge, below the glass.
static func monitor_lamp() -> Vector3:
	return monitor_place() * Vector3(0.09, 0.104, 0.2025)


## The four corners of the glass of the monitor: top left, top right, bottom right, bottom left.
static func glass_corners() -> PackedVector3Array:
	var base: Transform3D = monitor_place()
	var half: Vector2 = GLASS / 2.0
	return PackedVector3Array([
		base * (GLASS_AT + Vector3(-half.x, half.y, 0.0)), base * (GLASS_AT + Vector3(half.x, half.y, 0.0)),
		base * (GLASS_AT + Vector3(half.x, -half.y, 0.0)), base * (GLASS_AT + Vector3(-half.x, -half.y, 0.0)),
	])


## The fans of one piece of equipment, as `PcModel.fan_discs` gives them, in the room.
static func equipment_fans(id: String) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	match id:
		"garage_fan":
			var base: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(BOX_FAN_TURN)),
					BOX_FAN.position + Vector3(BOX_FAN.size.x / 2.0, 0.0, BOX_FAN.size.z / 2.0))
			out.append(base * Transform3D(Basis(Vector3.RIGHT * 0.19, Vector3.UP * 0.2, Vector3.BACK), Vector3(0.0, 0.3, -0.07)))
		"garage_vent":
			out.append(Transform3D(Basis(Vector3.RIGHT * 0.13, Vector3.UP * 0.13, Vector3.BACK),
					Vector3(WINDOW.end.x - WINDOW.size.x / 4.0, WINDOW.end.y - WINDOW.size.y / 4.0, 0.02)))
		"garage_rackfans":
			var tilt: Basis = Basis(Vector3.RIGHT, deg_to_rad(35.0))
			for fan: int in 3:
				out.append(Transform3D(tilt * Basis(Vector3.RIGHT * 0.055, Vector3.UP * 0.055, Vector3.BACK),
						RACK_FANS_AT + Vector3(float(fan - 1) * 0.14, 0.0, 0.0)))
	return out
