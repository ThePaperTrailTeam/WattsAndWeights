class_name Ink
extends RefCounted
## Draws flat shapes, lines of two weights, hatch patterns, and dot screens on one canvas
## item. It has no soft shape. All positions are in pixels of the game.
##
## With no canvas item, it draws nothing and counts the calls. A test uses this to run
## the drawing code of a picture with no screen.

## The width of the outline of an object.
const THICK: float = 2.5
## The width of a detail of an object.
const THIN: float = 1.0

var item: CanvasItem
## The number of drawing calls. A test reads it.
var calls: int = 0
## The move of the color plates against the line plate. A print has this fault.
var shift: Vector2 = Vector2.ZERO


func _init(target: CanvasItem) -> void:
	item = target


## A flat shape. It is on a color plate, so it moves by `shift`.
func fill(points: PackedVector2Array, color: Color) -> void:
	calls += 1
	if item == null:
		return
	if points.size() < 3:
		return
	item.draw_colored_polygon(_moved(points), color)


func box(rect: Rect2, color: Color) -> void:
	calls += 1
	if item == null:
		return
	item.draw_rect(Rect2(rect.position + shift, rect.size), color)


## The outline of a shape. It is on the line plate, so it does not move.
func edge(points: PackedVector2Array, color: Color, width: float = THICK,
		closed: bool = true) -> void:
	calls += 1
	if item == null:
		return
	var path: PackedVector2Array = points.duplicate()
	if closed:
		path.append(points[0])
	item.draw_polyline(path, color, width)
	if width >= 2.0:
		# A square on each corner closes the gap between two thick lines.
		for point: Vector2 in points:
			item.draw_rect(Rect2(point - Vector2(width, width) / 2.0, Vector2(width, width)), color)


func frame(rect: Rect2, color: Color, width: float = THICK) -> void:
	calls += 1
	if item == null:
		return
	item.draw_rect(rect, color, false, width)


func line(from: Vector2, to: Vector2, color: Color, width: float = THIN) -> void:
	calls += 1
	if item == null:
		return
	item.draw_line(from, to, color, width)


## A line of short parts, as a cut line or a chalk line.
func dashes(points: PackedVector2Array, color: Color, width: float, on: float,
		off: float) -> void:
	calls += 1
	if item == null:
		return
	var left: float = on
	var is_on: bool = true
	for index: int in points.size() - 1:
		var at: Vector2 = points[index]
		var to: Vector2 = points[index + 1]
		var length: float = at.distance_to(to)
		var way: Vector2 = (to - at) / maxf(length, 0.001)
		var done: float = 0.0
		while done < length:
			var step: float = minf(left, length - done)
			if is_on:
				item.draw_line(at + way * done, at + way * (done + step), color, width)
			done += step
			left -= step
			if left <= 0.001:
				is_on = not is_on
				left = on if is_on else off


func disc(center: Vector2, radius: float, color: Color) -> void:
	calls += 1
	if item == null:
		return
	item.draw_circle(center + shift, radius, color)


func ring(center: Vector2, radius: float, color: Color, width: float = THIN) -> void:
	calls += 1
	if item == null:
		return
	item.draw_circle(center, radius, color, false, width)


## A part of a ring, from one angle to a different angle.
func arc(center: Vector2, radius: float, from: float, to: float, color: Color,
		width: float = THIN) -> void:
	calls += 1
	if item == null:
		return
	item.draw_arc(center, radius, from, to, maxi(8, int(radius * absf(to - from) / 3.0)), color, width)


## Dots that fill a shape, as the screen of a print. It is on a color plate.
func dots(points: PackedVector2Array, pitch: float, radius: float, color: Color) -> void:
	calls += 1
	if item == null:
		return
	var area: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		area = area.expand(point)
	var row: int = 0
	var y: float = floorf(area.position.y / pitch) * pitch
	while y < area.end.y:
		var x: float = floorf(area.position.x / pitch) * pitch + (pitch / 2.0 if row % 2 == 1 else 0.0)
		while x < area.end.x:
			if Geometry2D.is_point_in_polygon(Vector2(x, y), points):
				item.draw_circle(Vector2(x, y) + shift, radius, color)
			x += pitch
		y += pitch * 0.5
		row += 1


## Text with its left end on `at`. `at.y` is the base line.
func text(font: Font, at: Vector2, value: String, size: int, color: Color) -> void:
	calls += 1
	if item == null:
		return
	item.draw_string(font, at, Language.of(value), HORIZONTAL_ALIGNMENT_LEFT, -1.0, TextSize.px(size), color)


## Text with its right end on `at`.
func text_right(font: Font, at: Vector2, value: String, size: int, color: Color) -> void:
	calls += 1
	if item == null:
		return
	item.draw_string(font, at - Vector2(width_of(font, value, size), 0.0), Language.of(value),
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, TextSize.px(size), color)


## Text with its center on `at.x`.
func text_center(font: Font, at: Vector2, value: String, size: int, color: Color) -> void:
	calls += 1
	if item == null:
		return
	item.draw_string(font, at - Vector2(width_of(font, value, size) / 2.0, 0.0), Language.of(value),
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, TextSize.px(size), color)


## One icon of the game, in one color.
func icon(name: String, at: Vector2, side: float, color: Color) -> void:
	calls += 1
	if item == null:
		return
	item.draw_texture_rect(Icon.texture(name, 24), Rect2(at, Vector2(side, side)), false, color)


## The number of lines that `text_block` makes from this text.
static func line_count(font: Font, value: String, size: int, width: float) -> int:
	var count: int = 0
	var line_text: String = ""
	for word: String in Language.of(value).split(" "):
		var longer: String = word if line_text.is_empty() else line_text + " " + word
		if width_of(font, longer, size) > width and not line_text.is_empty():
			count += 1
			line_text = word
		else:
			line_text = longer
	return count + (0 if line_text.is_empty() else 1)


## Turns and moves all that the item draws after this call. Call `upright` to stop.
func tilt(center: Vector2, degrees: float) -> void:
	calls += 1
	if item == null:
		return
	var turn: Transform2D = Transform2D(deg_to_rad(degrees), Vector2.ZERO)
	item.draw_set_transform_matrix(Transform2D(turn.x, turn.y, center - turn * center))


func upright() -> void:
	calls += 1
	if item == null:
		return
	item.draw_set_transform_matrix(Transform2D.IDENTITY)


## The text with an end of three dots, if it is wider than `room`.
static func cut(font: Font, value: String, size: int, room: float) -> String:
	if width_of(font, value, size) <= room:
		return value
	var short: String = Language.of(value)
	while not short.is_empty() and width_of(font, short + "...", size) > room:
		short = short.left(-1)
	return short.strip_edges(false) + "..."


static func width_of(font: Font, value: String, size: int) -> float:
	return font.get_string_size(Language.of(value), HORIZONTAL_ALIGNMENT_LEFT, -1.0, TextSize.px(size)).x


static func corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y),
	])


## The points of a ring, for a shape with a round side.
static func oval(center: Vector2, radius: Vector2, from: float = 0.0, to: float = TAU,
		steps: int = 24) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in steps + 1:
		var at: float = lerpf(from, to, float(index) / float(steps))
		points.append(center + Vector2(cos(at), sin(at)) * radius)
	return points


func _moved(points: PackedVector2Array) -> PackedVector2Array:
	if shift == Vector2.ZERO:
		return points
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		out.append(point + shift)
	return out
