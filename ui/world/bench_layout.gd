class_name BenchLayout
extends RefCounted
## The places of the workshop: the open case on the bench, the free parts at its left,
## the paper and the switch at its right, and the camera of a person who bends over the
## bench and looks down. All functions are static and need no mesh. The room is the room
## of `GarageLayout`.

## The angle of the camera from the top to the bottom of the view, in a window that is
## 16:9 or wider. A narrower window gets a larger angle, so that it shows the same width
## of the bench.
const FOV_WIDE: float = 47.0
## The height of the text on the wide sheet in a view of 1280 x 720, in pixels.
const SHEET_TEXT: float = 110.0
## The camera looks down at this angle. The eyes are this far above the top of the bench.
const TILT: float = 66.0
const EYE_HEIGHT: float = 0.84
## The camera is this far to the left of the middle of the bench, because the paper at
## the right is at the wall, where the view is wider.
const EYE_SHIFT: float = 0.03
## The number of places for free parts on the bench: two columns of four, at the left of the case.
const FREE_PLACES: int = 8
## The size of one place for a free part: along the bench, and from the person to the wall.
## A place is as long as the view permits: the left end of the left place is at the left
## edge of a view of 16:9. Two cards of 257 mm lie side by side and do not touch.
const FREE_CELL: Vector2 = Vector2(0.262, 0.17)
## The size of a usual case: from the back to the front, the height, and the width.
const USUAL_CASE: Vector3 = Vector3(0.411, 0.465, 0.212)
## A case that is longer than this covers the free places next to it.
const LONG_CASE: float = 0.6
## The case lies this far to the right of the middle of the bench, and this far from the
## edge of the bench that is near the person.
const CASE_SHIFT: float = 0.12
const CASE_EDGE: float = 0.08
## The gap between the case and the free parts, and between the case and the paper. The
## top of the case is nearer to the eyes than the bench, so it hides more at the right.
## At the left, the wall of the case hides this much of the bench, so no part lies there.
const GAP: float = 0.02
const LIST_GAP: float = 0.13
## The paper for the list of parts and the result of the test, and the box of the switch.
const LIST: Vector2 = Vector2(0.2, 0.29)
## The paper lies a little turned, in degrees. The clip at its top holds it on its board.
const LIST_TURN: float = -2.0
const LIST_CLIP: Vector3 = Vector3(0.018, 0.012, 0.07)
const SWITCH: Vector3 = Vector3(0.12, 0.035, 0.12)
## The slip of paper between the case and the person, for the actions on the full PC.
const SLIP: Vector2 = Vector2(0.52, 0.062)
## The sheet on the wall above the bench: its width along the wall, and its height.
const WALL_SHEET: Vector2 = Vector2(0.9, 0.3)
## The strips of tape on that sheet, their size, and the gap between a strip and the text.
const WALL_TAPE: Vector2 = GarageLayout.NOTE_TAPE * 1.3
const TAPE_GAP: float = 0.004


## The top of the bench.
static func top() -> float:
	return GarageLayout.BENCH.end.y


## The angle of the camera from the top to the bottom, for a view of this shape.
static func fov(aspect: float = 16.0 / 9.0) -> float:
	if aspect >= 16.0 / 9.0:
		return FOV_WIDE
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV_WIDE) / 2.0) * (16.0 / 9.0) / maxf(aspect, 0.5)))


## The place along the bench of the middle of the case.
static func case_z() -> float:
	return GarageLayout.BENCH.get_center().z + CASE_SHIFT


## The angle at which the camera looks down, for a view of this shape. The lowest line
## of the view stays at the edge of the bench, so a narrow window shows more wall and no floor.
static func tilt(aspect: float = 16.0 / 9.0) -> float:
	return TILT - (fov(aspect) - FOV_WIDE) / 2.0


## The eyes of a person who bends over the bench: above its near edge.
static func eye_at() -> Vector3:
	var bench: AABB = GarageLayout.BENCH
	# The lowest line of the view goes down from the eyes to the edge of the bench.
	var back: float = EYE_HEIGHT / tan(deg_to_rad(TILT + FOV_WIDE / 2.0))
	return Vector3(bench.position.x - back, bench.end.y + EYE_HEIGHT, bench.get_center().z - EYE_SHIFT)


## The point of the bench that the camera looks at.
static func target(aspect: float = 16.0 / 9.0) -> Vector3:
	var down: float = deg_to_rad(tilt(aspect))
	return eye_at() + Vector3(cos(down), -sin(down), 0.0) * (EYE_HEIGHT / sin(down))


## The camera: the eyes of a person who bends over the bench.
static func eye(aspect: float = 16.0 / 9.0) -> Transform3D:
	return Transform3D.IDENTITY.translated(eye_at()).looking_at(target(aspect), Vector3.UP)


## The place of a case of this size on the bench. The case lies on its closed side, so
## the person looks into it. The front of the case is to the right of the person, and
## the top of the case is at the wall. The front of each case is at the same place, so
## a long case comes nearer to the free parts, and not to the paper. Only a case that is too
## long for this goes a little to the paper.
static func case_place(body: Vector3 = USUAL_CASE) -> Transform3D:
	var bench: AABB = GarageLayout.BENCH
	var basis: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
	var near: float = bench.position.x + minf(CASE_EDGE, maxf(bench.size.x - body.y, 0.0) / 2.0)
	var more: float = maxf(body.x - USUAL_CASE.x - GAP - FREE_CELL.x + 0.002, 0.0)
	return Transform3D(basis, Vector3(near, bench.end.y + body.z / 2.0, case_z() + (USUAL_CASE.x - body.x) / 2.0 + more))


## The middle of the case on the top of the bench.
static func case_middle(body: Vector3 = USUAL_CASE) -> Vector3:
	return Vector3(case_place(body).origin.x + body.y / 2.0, top(), case_place(body).origin.z)


## The middle of one place for a free part, on the top of the bench. The places are two
## columns at the left of the case. The two places near the person come first.
static func free_place(index: int) -> Vector3:
	var bench: AABB = GarageLayout.BENCH
	var safe: int = clampi(index, 0, FREE_PLACES - 1)
	@warning_ignore("integer_division")
	var row: float = float(safe / 2)
	var along: float = case_z() - USUAL_CASE.x / 2.0 - GAP - FREE_CELL.x * (1.5 - float(safe % 2))
	return Vector3(bench.position.x + 0.03 + FREE_CELL.y * (0.5 + row), bench.end.y, along)


## The paper at the right of the case, for the list of the parts and the result of the test.
static func list_box() -> AABB:
	var bench: AABB = GarageLayout.BENCH
	var left: float = case_z() + USUAL_CASE.x / 2.0 + LIST_GAP
	return AABB(Vector3(bench.end.x - 0.07 - LIST.y, bench.end.y, left), Vector3(LIST.y, 0.001, LIST.x))


## The place of that paper: its middle, with +X to its right side and +Y to its top.
static func list_place() -> Transform3D:
	var box: AABB = list_box()
	var lies: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)).rotated(Vector3.UP, deg_to_rad(LIST_TURN))
	return Transform3D(lies, Vector3(box.get_center().x, top() + 0.0046, box.get_center().z))


## The middle of the clip of that paper.
static func list_clip() -> Vector3:
	return Vector3(list_box().end.x - 0.004, top() + 0.01, list_box().get_center().z)


## A point of that paper in the room. `at` is in millimeters from its top left corner, to the right and down.
static func list_point(at: Vector2) -> Vector3:
	return list_place() * Vector3(at.x / 1000.0 - LIST.x / 2.0, LIST.y / 2.0 - at.y / 1000.0, 0.0)


## The area of that paper in the view.
static func list_rect(size: Vector2) -> Rect2:
	var out: Rect2 = Rect2(project(list_point(Vector2.ZERO), size), Vector2.ZERO)
	for corner: Vector2 in [Vector2(LIST.x, 0.0), LIST, Vector2(0.0, LIST.y)]:
		out = out.expand(project(list_point(corner * 1000.0), size))
	return out


## The way from the millimeters of that paper to the pixels of the view, near one point of the paper.
## A word that draws with it lies in the plane of the paper.
static func list_page(at: Vector2, size: Vector2) -> Transform2D:
	var middle: Vector2 = project(list_point(at), size)
	var right: Vector2 = (project(list_point(at + Vector2(1.0, 0.0)), size) - project(list_point(at - Vector2(1.0, 0.0)), size)) / 2.0
	var down: Vector2 = (project(list_point(at + Vector2(0.0, 1.0)), size) - project(list_point(at - Vector2(0.0, 1.0)), size)) / 2.0
	return Transform2D(right, down, middle - right * at.x - down * at.y)


## The part of that paper that the clip hides, in millimeters from its top edge.
static func list_clear() -> float:
	var paper: Transform3D = list_place()
	var eyes: Vector3 = eye_at()
	var plane: Plane = Plane(paper.basis.z.normalized(), paper.origin)
	var low: float = 0.0
	for index: int in 8:
		var corner: Vector3 = AABB(list_clip() - LIST_CLIP / 2.0, LIST_CLIP).get_endpoint(index)
		var hit: Variant = plane.intersects_ray(eyes, corner - eyes)
		if hit != null:
			low = maxf(low, (LIST.y / 2.0 - (paper.affine_inverse() * (hit as Vector3)).y) * 1000.0)
	return low


## The slip of paper in front of the case. Its left end is at the free parts.
static func slip_box() -> AABB:
	var bench: AABB = GarageLayout.BENCH
	return AABB(Vector3(bench.position.x + 0.008, bench.end.y + 0.004, case_z() - USUAL_CASE.x / 2.0 - 0.01),
			Vector3(SLIP.y, 0.001, SLIP.x))


## The middle of a free case before the PC has one: the middle of the mat. It is the first thing
## that a new player sees.
static func first_case_place() -> Vector3:
	var bench: AABB = GarageLayout.BENCH
	var left: float = free_place(0).z - FREE_CELL.x / 2.0
	return Vector3(bench.position.x + CASE_EDGE + USUAL_CASE.y / 2.0, bench.end.y, (left + case_z() + USUAL_CASE.x / 2.0) / 2.0)


## The place of the vise on the near corner of the bench. During a move, it is between the camera and the case.
static func vise_place() -> Transform3D:
	var bench: AABB = GarageLayout.BENCH
	return Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(bench.position.x + 0.13, bench.size.y, bench.end.z - 0.09))


## The box of the power switch of the test bench: at the right of the case, between the
## paper and the person.
static func switch_box() -> AABB:
	var bench: AABB = GarageLayout.BENCH
	var left: float = case_z() + USUAL_CASE.x / 2.0 + LIST_GAP
	return AABB(Vector3(bench.position.x + 0.15, bench.end.y, left), SWITCH)


## The wide sheet that is taped to the wall above the bench, for the name and the values
## of the PC on the bench. Its low edge is a little above the top of the bench. The view
## shows only its low part, because the camera looks down.
static func wall_sheet_box() -> AABB:
	var bench: AABB = GarageLayout.BENCH
	# The sheet is above the case, and not above the free parts: a high part in the row at
	# the wall would cover its text.
	var middle: float = case_z() - 0.03
	return AABB(Vector3(bench.end.x - 0.004, bench.end.y + 0.012, middle - WALL_SHEET.x / 2.0), Vector3(0.002, WALL_SHEET.y, WALL_SHEET.x))


## The part of the sheet on the wall that the view shows, in pixels: from the low edge of
## the sheet to the top of the view. A narrow window shows the full sheet: then the area ends below the tape
## at the top of the sheet.
static func wall_sheet_rect(size: Vector2) -> Rect2:
	var box: AABB = wall_sheet_box()
	var top: float = 0.0
	for place: Transform3D in wall_tapes():
		if place.origin.y > box.get_center().y:
			for corner: Vector3 in _strip_corners(place):
				top = maxf(top, ceilf(project(corner, size).y))
	var low_left: Vector2 = project(Vector3(box.position.x, box.position.y, box.position.z), size)
	var low_right: Vector2 = project(Vector3(box.position.x, box.position.y, box.end.z), size)
	# The text needs only the upper part of a full sheet, and this part is wider than the low edge.
	var low: float = minf(low_left.y, low_right.y)
	if top > 0.0:
		low = minf(low, top + SHEET_TEXT * minf(size.x / 1280.0, size.y / 720.0))
	# The sides of the sheet lean out at the top of the view. The area is the part between them.
	var high_left: Vector2 = project(Vector3(box.position.x, box.position.y + 0.08, box.position.z), size)
	var high_right: Vector2 = project(Vector3(box.position.x, box.position.y + 0.08, box.end.z), size)
	var left: float = maxf(_side_x(low_left, high_left, top), _side_x(low_left, high_left, low))
	var right: float = minf(_side_x(low_right, high_right, top), _side_x(low_right, high_right, low))
	return Rect2(Vector2(ceilf(left), top), Vector2(floorf(right) - ceilf(left), floorf(low) - top))


## The place from left to right of a side of the sheet at one height of the view. The side goes through two points.
static func _side_x(low: Vector2, high: Vector2, y: float) -> float:
	return lerpf(low.x, high.x, (low.y - y) / maxf(low.y - high.y, 0.001))


## The space that the tape at the two low corners takes from the left side and from the right side of
## `wall_sheet_rect`, in pixels. The lowest line of the text starts and ends beside the tape.
static func wall_tape_room(size: Vector2) -> Vector2:
	var box: AABB = wall_sheet_box()
	var area: Rect2 = wall_sheet_rect(size)
	var out: Vector2 = Vector2.ZERO
	for place: Transform3D in wall_tapes():
		if place.origin.y > box.get_center().y:
			continue
		for corner: Vector3 in _strip_corners(place):
			var is_left: bool = corner.z < box.get_center().z
			var beside: float = project(corner + Vector3(0.0, 0.0, TAPE_GAP if is_left else -TAPE_GAP), size).x
			if is_left:
				out.x = maxf(out.x, beside - area.position.x)
			else:
				out.y = maxf(out.y, area.end.x - beside)
	return out.ceil()


## The places of the strips of tape on the wide sheet: two at its low corners, and two at its top.
static func wall_tapes() -> Array[Transform3D]:
	var box: AABB = wall_sheet_box()
	var faces_room: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	var out: Array[Transform3D] = []
	for end: float in [-1.0, 1.0]:
		out.append(Transform3D(faces_room.rotated(Vector3(-1.0, 0.0, 0.0), deg_to_rad(38.0 * end)),
				Vector3(box.position.x - 0.0012, box.position.y + 0.03, box.get_center().z + end * (box.size.z / 2.0 - 0.006))))
		out.append(Transform3D(faces_room.rotated(Vector3(-1.0, 0.0, 0.0), deg_to_rad(-4.0 * end)),
				Vector3(box.position.x - 0.0012, box.end.y - 0.004, box.get_center().z + end * box.size.z * 0.3)))
	return out


## The four corners of each strip of tape of the wide sheet, in the room.
static func wall_tape_corners() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for place: Transform3D in wall_tapes():
		out.append(_strip_corners(place))
	return out


static func _strip_corners(place: Transform3D) -> PackedVector3Array:
	var half: Vector2 = WALL_TAPE / 2.0
	return PackedVector3Array([place * Vector3(-half.x, half.y, 0.0), place * Vector3(half.x, half.y, 0.0),
			place * Vector3(half.x, -half.y, 0.0), place * Vector3(-half.x, -half.y, 0.0)])


## The place of one lamp of the switch box: `good` or `bad`.
static func lamp_point(kind: String) -> Vector3:
	var box: AABB = switch_box()
	return box.position + box.size * Vector3(0.72, 1.0, 0.3 if kind == "good" else 0.7)


## The place of a point of the room in the view of the workshop, in pixels.
static func project(point: Vector3, size: Vector2) -> Vector2:
	var aspect: float = size.x / maxf(size.y, 1.0)
	return GarageLayout.project_from(eye(aspect), fov(aspect), point, size)


## The rectangle around a box in the view of the workshop. `base` is the place of the box.
static func box_rect(box: AABB, size: Vector2, base: Transform3D = Transform3D.IDENTITY) -> Rect2:
	var out: Rect2 = Rect2()
	for index: int in 8:
		var at: Vector2 = project(base * box.get_endpoint(index), size)
		out = Rect2(at, Vector2.ZERO) if index == 0 else out.expand(at)
	return out


## The point above the bench that is below a point of the view, at a height above the
## top of the bench. The part in the hand of the player is near it.
static func hand_place(point: Vector2, size: Vector2, height: float) -> Vector3:
	var aspect: float = size.x / maxf(size.y, 1.0)
	var camera: Transform3D = eye(aspect)
	var focal: float = size.y / 2.0 / tan(deg_to_rad(fov(aspect)) / 2.0)
	var way: Vector3 = camera.basis * Vector3((point.x - size.x / 2.0) / focal, -(point.y - size.y / 2.0) / focal, -1.0).normalized()
	var bench: AABB = GarageLayout.BENCH
	var level: float = bench.end.y + height
	var far: float = (level - camera.origin.y) / minf(way.y, -0.05)
	var at: Vector3 = camera.origin + way * far
	# The hand stays above the bench.
	return Vector3(clampf(at.x, bench.position.x, bench.end.x), level, clampf(at.z, bench.position.z, bench.end.z))


## The area of one place for a free part in the view.
static func free_rect(index: int, size: Vector2) -> Rect2:
	return span_rect(index, 1, 1, size)


## The paper tag with the values of the free part of one place: at the edge of the place
## that is near the person. It has whole pixels, so that its text is sharp.
static func tag_rect(index: int, size: Vector2) -> Rect2:
	return span_tag(index, 1, 1, size)


## The middle of the places that a large free part takes: `rows` places from the person
## to the wall, and `columns` places from left to right. `first` is the place that is
## nearest to the person, at the left.
static func span_place(first: int, rows: int, columns: int) -> Vector3:
	return (free_place(first) + free_place(first + (rows - 1) * 2 + columns - 1)) / 2.0


## The area of the places that a free part takes, in the view.
static func span_rect(first: int, rows: int, columns: int, size: Vector2) -> Rect2:
	var middle: Vector3 = span_place(first, rows, columns)
	var deep: float = FREE_CELL.y * float(rows)
	var wide: float = FREE_CELL.x * float(columns)
	# The area is flat on the bench, and smaller than the places, so that two areas do not touch.
	return box_rect(AABB(middle - Vector3(deep / 2.0 - 0.012, 0.0, wide / 2.0 - 0.03), Vector3(deep - 0.024, 0.0, wide - 0.06)), size)


## The point of the bench where the tag of a free part lies: at the edge of its places near the person.
static func tag_point(first: int, rows: int, columns: int) -> Vector3:
	return span_place(first, rows, columns) - Vector3(FREE_CELL.y * float(rows) / 2.0 - 0.012, 0.0, 0.0)


## The tag of the places that a free part takes, in the view.
static func span_tag(first: int, rows: int, columns: int, size: Vector2) -> Rect2:
	var at: Vector2 = project(tag_point(first, rows, columns), size)
	var scale: float = size.y / 720.0
	var tag: Vector2 = Vector2(118.0, 19.0) * scale
	return Rect2((at - Vector2(tag.x / 2.0, tag.y * 0.6)).round(), tag.round())
