class_name BenchLayout
extends RefCounted
## The places of the workshop: the open case on the bench, the free parts at its two
## sides, and the camera of a person who stands at the bench and looks down. All functions
## are static and need no mesh. The room is the room of `GarageLayout`.

## The angle of the camera from the top to the bottom of the view.
const FOV: float = 54.0
## The number of places for free parts on the bench: four at each side of the case.
const FREE_PLACES: int = 8
## The size of one place for a free part: along the bench, and from the person to the wall.
const FREE_CELL: Vector2 = Vector2(0.24, 0.24)
## The size of a usual case: from the back to the front, the height, and the width.
const USUAL_CASE: Vector3 = Vector3(0.411, 0.465, 0.212)


## The top of the bench.
static func top() -> float:
	return GarageLayout.BENCH.end.y


## The point on the bench that the camera looks at.
static func target() -> Vector3:
	var bench: AABB = GarageLayout.BENCH
	return Vector3(bench.get_center().x, bench.end.y + 0.08, bench.get_center().z)


## The camera: the eyes of a person who stands at the long side of the bench.
static func eye() -> Transform3D:
	var bench: AABB = GarageLayout.BENCH
	var at: Vector3 = Vector3(bench.position.x - 0.42, bench.end.y + 1.0, bench.get_center().z)
	return Transform3D.IDENTITY.translated(at).looking_at(target(), Vector3.UP)


## The place of a case of this size on the bench. The case lies on its closed side, so
## the person looks into it. The front of the case is to the right of the person, and
## the top of the case is at the wall.
static func case_place(body: Vector3 = USUAL_CASE) -> Transform3D:
	var bench: AABB = GarageLayout.BENCH
	var basis: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
	return Transform3D(basis, Vector3(bench.get_center().x - body.y / 2.0, bench.end.y + body.z / 2.0, bench.get_center().z))


## The middle of one place for a free part, on the top of the bench. The places 0 to 3
## are at the left of the case, and 4 to 7 at the right. In each group, the two places
## near the person come first.
static func free_place(index: int) -> Vector3:
	var bench: AABB = GarageLayout.BENCH
	var safe: int = clampi(index, 0, FREE_PLACES - 1)
	var in_group: int = safe % 4
	var column: float = float(in_group % 2)
	@warning_ignore("integer_division")
	var row: float = float(in_group / 2)
	var half_case: float = USUAL_CASE.x / 2.0 + 0.13
	var along: float = bench.get_center().z - half_case - FREE_CELL.x * (1.5 - column) if safe < 4 \
			else bench.get_center().z + half_case + FREE_CELL.x * (0.5 + column)
	return Vector3(bench.position.x + 0.03 + FREE_CELL.y * (0.5 + row), bench.end.y, along)


## The place of a point of the room in the view of the workshop, in pixels.
static func project(point: Vector3, size: Vector2) -> Vector2:
	return GarageLayout.project_from(eye(), FOV, point, size)


## The rectangle around a box in the view of the workshop. `base` is the place of the box.
static func box_rect(box: AABB, size: Vector2, base: Transform3D = Transform3D.IDENTITY) -> Rect2:
	var out: Rect2 = Rect2()
	for index: int in 8:
		var at: Vector2 = project(base * box.get_endpoint(index), size)
		out = Rect2(at, Vector2.ZERO) if index == 0 else out.expand(at)
	return out


## The point above the bench that is below a point of the view, at a height above the
## top of the bench. The part in the hand of the player is there.
static func hand_place(point: Vector2, size: Vector2, height: float) -> Vector3:
	var camera: Transform3D = eye()
	var focal: float = size.y / 2.0 / tan(deg_to_rad(FOV) / 2.0)
	var way: Vector3 = camera.basis * Vector3((point.x - size.x / 2.0) / focal, -(point.y - size.y / 2.0) / focal, -1.0).normalized()
	var bench: AABB = GarageLayout.BENCH
	var level: float = bench.end.y + height
	var far: float = (level - camera.origin.y) / minf(way.y, -0.05)
	var at: Vector3 = camera.origin + way * far
	# The hand stays above the bench.
	return Vector3(clampf(at.x, bench.position.x, bench.end.x), level, clampf(at.z, bench.position.z, bench.end.z))


## The area of one place for a free part in the view.
static func free_rect(index: int, size: Vector2) -> Rect2:
	var middle: Vector3 = free_place(index)
	# The area is flat on the bench, and smaller than the place, so that two areas do not touch.
	return box_rect(AABB(middle - Vector3(FREE_CELL.y / 2.0 - 0.02, 0.0, FREE_CELL.x / 2.0 - 0.04),
			Vector3(FREE_CELL.y - 0.04, 0.0, FREE_CELL.x - 0.08)), size)
