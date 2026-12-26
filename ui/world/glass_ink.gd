class_name GlassInk
extends RefCounted
## Draws the picture of the computer on the glass of a monitor in the room, while the system itself is not
## there. `corners` has the four corners of the glass on the screen: top left, top right, bottom right,
## bottom left.


## The colors of the system that the player uses.
static func scheme_of(state: GameState) -> OsScheme:
	if state != null and state.active.has("scheme") and OsScheme.find(state.active["scheme"]) != null:
		return OsScheme.find(state.active["scheme"])
	return OsScheme.standard()


## The desktop of Shutters 99 with two windows.
static func desktop(item: CanvasItem, corners: PackedVector2Array, scheme: OsScheme) -> void:
	panel(item, corners, Rect2(0.0, 0.0, 1.0, 1.0), scheme.wall)
	panel(item, corners, Rect2(0.0, 0.9, 1.0, 0.1), scheme.face)
	panel(item, corners, Rect2(0.02, 0.92, 0.14, 0.06), scheme.light)
	panel(item, corners, Rect2(0.22, 0.14, 0.56, 0.62), scheme.face)
	panel(item, corners, Rect2(0.22, 0.14, 0.56, 0.08), scheme.title)
	panel(item, corners, Rect2(0.26, 0.28, 0.48, 0.42), scheme.field)
	panel(item, corners, Rect2(0.56, 0.4, 0.36, 0.4), scheme.face)
	panel(item, corners, Rect2(0.56, 0.4, 0.36, 0.07), scheme.title)
	for icon: int in 4:
		panel(item, corners, Rect2(0.05, 0.08 + float(icon) * 0.19, 0.08, 0.1), scheme.wall_text)


## A letter that is closed, at the top right: a message waits.
static func letter(item: CanvasItem, corners: PackedVector2Array, level: float) -> void:
	panel(item, corners, Rect2(0.7, 0.05, 0.25, 0.22), Color(Tone.SPOT, level))
	panel(item, corners, Rect2(0.72, 0.075, 0.21, 0.17), Color(Tone.BONE, level))
	fill(item, corners, [Vector2(0.72, 0.075), Vector2(0.93, 0.075), Vector2(0.825, 0.175)], Color(Tone.SPOT_LOW, level))


## A rectangle of the screen, from 0 to 1.
static func panel(item: CanvasItem, corners: PackedVector2Array, part: Rect2, color: Color) -> void:
	fill(item, corners, [part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)], color)


## A shape of the screen. Its points are from 0 to 1.
static func fill(item: CanvasItem, corners: PackedVector2Array, shape: Array[Vector2], color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for uv: Vector2 in shape:
		points.append(corners[0].lerp(corners[1], uv.x).lerp(corners[3].lerp(corners[2], uv.x), uv.y))
	if can_fill(points):
		item.draw_colored_polygon(points, color)


## False for a shape that the engine cannot fill. During a turn, the camera can pass the glass,
## and then two sides of its shape cross.
static func can_fill(points: PackedVector2Array) -> bool:
	return not Geometry2D.triangulate_polygon(points).is_empty()
