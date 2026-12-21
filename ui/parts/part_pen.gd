class_name PartPen
extends RefCounted
## Draws the shapes of a part on one canvas item.
## Each position and size is in millimeters of the real part. The pen changes it to pixels.

## A value that is not a real color. `box` takes it as "the same as the top color".
const NONE: Color = Color(0.0, 0.0, 0.0, -1.0)

var item: CanvasItem
## The pixel position of the point (0, 0) of the part.
var origin: Vector2
## Pixels for each millimeter.
var scale: float
## The pixels of the screen for each pixel of the game. It is 2 on a screen of 2560 x 1440.
var zoom: float
## False for a small picture. Then the pen does not draw the smallest shapes.
var detail: bool
## False for a very small picture. Then the pen does not make the edges of shapes smooth,
## because an edge is one pixel. This halves the work of the graphics card in the room.
var smooth: bool

static var _glow: GradientTexture2D


func _init(target: CanvasItem, at: Vector2, px_per_mm: float) -> void:
	item = target
	origin = at
	scale = px_per_mm
	zoom = 1.0
	if target.is_inside_tree():
		zoom = maxf(target.get_viewport_transform().get_scale().x, 0.1)
	detail = px_per_mm * zoom >= 0.45
	smooth = px_per_mm * zoom >= 0.7


func px(point: Vector2) -> Vector2:
	return origin + point * scale


## A line width in pixels. A line is never thinner than one pixel of the screen.
func width(mm: float) -> float:
	return maxf(1.0 / zoom, mm * scale)


## A filled box. The color changes from `top` to `bottom`.
func box(rect: Rect2, corner: float, top: Color, bottom: Color = NONE) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var low: Color = top if bottom == NONE else bottom
	var points: PackedVector2Array = _round_points(rect, corner)
	var colors: PackedColorArray = PackedColorArray()
	var y0: float = px(rect.position).y
	var height: float = maxf(rect.size.y * scale, 0.001)
	for point: Vector2 in points:
		colors.append(top.lerp(low, clampf((point.y - y0) / height, 0.0, 1.0)))
	item.draw_polygon(points, colors)
	if smooth:
		# A thin line with soft sides makes the edge of the shape smooth.
		points.append(points[0])
		colors.append(colors[0])
		item.draw_polyline_colors(points, colors, 1.0 / zoom, true)


## The outline of a box.
func frame(rect: Rect2, corner: float, color: Color, mm: float = 0.0) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var points: PackedVector2Array = _round_points(rect, corner)
	points.append(points[0])
	item.draw_polyline(points, color, width(mm), true)


func disc(center: Vector2, radius: float, color: Color) -> void:
	item.draw_circle(px(center), maxf(radius * scale, 0.5), color, true, -1.0, true)


func ring(center: Vector2, radius: float, color: Color, mm: float = 0.0) -> void:
	item.draw_circle(px(center), maxf(radius * scale, 0.5), color, false, width(mm), true)


func line(from: Vector2, to: Vector2, color: Color, mm: float = 0.0) -> void:
	item.draw_line(px(from), px(to), color, width(mm), true)


## A line through some points, with round ends.
func path(points: PackedVector2Array, color: Color, mm: float) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		out.append(px(point))
	var size: float = width(mm)
	item.draw_polyline(out, color, size, true)
	if size >= 3.0:
		for point: Vector2 in out:
			item.draw_circle(point, size / 2.0, color, true, -1.0, true)


## A filled shape with straight sides.
func shape(points: PackedVector2Array, color: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		out.append(px(point))
	item.draw_colored_polygon(out, color)
	if smooth:
		out.append(out[0])
		item.draw_polyline(out, color, 1.0 / zoom, true)


## Level lines that fill `rect` from the top to the bottom.
func rows(rect: Rect2, pitch: float, color: Color, mm: float = 0.0) -> void:
	var step: float = _pitch(pitch)
	var y: float = rect.position.y + step / 2.0
	while y < rect.end.y:
		line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), color, mm)
		y += step


## Upright lines that fill `rect` from the left to the right.
func columns(rect: Rect2, pitch: float, color: Color, mm: float = 0.0) -> void:
	var step: float = _pitch(pitch)
	var x: float = rect.position.x + step / 2.0
	while x < rect.end.x:
		line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), color, mm)
		x += step


## Dots that fill `rect`. Each second row moves by half a step, as in a mesh.
func dots(rect: Rect2, pitch: float, radius: float, color: Color) -> void:
	var step: float = _pitch(pitch)
	var size: float = radius * step / pitch
	var row: int = 0
	var y: float = rect.position.y + step / 2.0
	while y < rect.end.y:
		var x: float = rect.position.x + (step / 2.0 if row % 2 == 0 else step)
		while x < rect.end.x - size:
			disc(Vector2(x, y), size, color)
			x += step
		y += step * 0.87
		row += 1


## Text with its center on `center`. `height` is the height of a capital letter.
func text(center: Vector2, value: String, height: float, color: Color) -> void:
	var size: int = roundi(height * scale / 0.73)
	if float(size) * zoom < 6.0:
		return
	var font: Font = ThemeBuilder.mono()
	var extent: Vector2 = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
	var at: Vector2 = px(center)
	at.x -= extent.x / 2.0
	at.y += (font.get_ascent(size) - font.get_descent(size)) / 2.0
	item.draw_string(font, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)


## The head of a screw.
func screw(center: Vector2, radius: float) -> void:
	disc(center, radius, Palette.ALU_LOW)
	if detail:
		ring(center, radius, Palette.STEEL_DARK)
		var arm: Vector2 = Vector2(radius * 0.55, radius * 0.55)
		line(center - arm, center + arm, Palette.STEEL_DARK)


## The hole that a fan turns in. Draw it on the body, below the fan.
func fan_well(center: Vector2, radius: float) -> void:
	disc(center, radius + 1.6, Palette.STEEL_EDGE)
	disc(center, radius + 0.6, Palette.PLASTIC)


## The blades of a fan, with the center of the fan on `center`.
## A node of its own shows them, so that the node can turn and the pen does not draw again.
func fan_blades(center: Vector2, radius: float, blades: int) -> void:
	var inner: float = radius * 0.3
	var outer: float = radius * 0.95
	var turn: float = TAU / float(blades)
	for index: int in blades:
		var start: float = turn * float(index)
		var points: PackedVector2Array = PackedVector2Array()
		var lead: PackedVector2Array = PackedVector2Array()
		for step: int in 6:
			var share: float = float(step) / 5.0
			var reach: float = lerpf(inner, outer, share)
			var at: float = start + 0.75 * share * share
			lead.append(center + Vector2.from_angle(at) * reach)
		points.append_array(lead)
		for step: int in range(5, -1, -1):
			var share: float = float(step) / 5.0
			var reach: float = lerpf(inner, outer, share)
			var at: float = start + 0.75 * share * share + turn * lerpf(0.62, 0.74, share)
			points.append(center + Vector2.from_angle(at) * reach)
		shape(points, Palette.STEEL_HIGH)
		if detail:
			path(lead, Palette.STEEL_EDGE, 0.0)


## The disc that a person sees in place of the blades of a very fast fan.
func fan_blur(center: Vector2, radius: float) -> void:
	disc(center, radius * 0.95, Palette.fade(Palette.STEEL_HIGH, 0.55))
	ring(center, radius * 0.72, Palette.fade(Palette.STEEL_EDGE, 0.35), radius * 0.08)
	ring(center, radius * 0.5, Palette.fade(Palette.STEEL_DARK, 0.3), radius * 0.06)


## The hub in the center of a fan. It does not turn.
func fan_hub(center: Vector2, radius: float, color: Color) -> void:
	disc(center, radius * 0.34, Palette.STEEL_DARK)
	ring(center, radius * 0.34, Palette.STEEL_EDGE)
	disc(center, radius * 0.2, color)


## A soft light. `strength` from 0 to 1 is its opacity in the center.
func glow(center: Vector2, radius: float, color: Color, strength: float) -> void:
	glow_oval(center, Vector2(radius, radius), color, strength)


## A soft light with a different size across and down, as a light on a floor.
func glow_oval(center: Vector2, radius: Vector2, color: Color, strength: float) -> void:
	if strength <= 0.0:
		return
	if _glow == null:
		var gradient: Gradient = Gradient.new()
		gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		gradient.add_point(0.35, Color(1.0, 1.0, 1.0, 0.4))
		_glow = GradientTexture2D.new()
		_glow.gradient = gradient
		_glow.width = 64
		_glow.height = 64
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
	var reach: Vector2 = radius * scale
	item.draw_texture_rect(
			_glow, Rect2(px(center) - reach, reach * 2.0), false,
			Palette.fade(color, clampf(strength, 0.0, 1.0)))


## A small light with a soft light around it. `level` 0 is off.
func lamp(center: Vector2, radius: float, color: Color, level: float) -> void:
	disc(center, radius, Palette.mix(Palette.PLASTIC_HIGH, color, level))
	glow(center, radius * 5.0, color, 0.55 * level)


## A pitch that is not less than two pixels, so that lines do not join.
func _pitch(mm: float) -> float:
	var step: float = maxf(mm, 0.1)
	while step * scale * zoom < 2.0:
		step *= 2.0
	return step


## The pixel points of a box with round corners.
func _round_points(rect: Rect2, corner: float) -> PackedVector2Array:
	var from: Vector2 = px(rect.position)
	var to: Vector2 = px(rect.end)
	var radius: float = minf(corner * scale, minf(to.x - from.x, to.y - from.y) / 2.0)
	if radius < 1.0:
		return PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])
	var steps: int = clampi(int(radius / 1.5) + 2, 2, 8)
	var centers: Array[Vector2] = [
		Vector2(to.x - radius, from.y + radius), Vector2(to.x - radius, to.y - radius),
		Vector2(from.x + radius, to.y - radius), Vector2(from.x + radius, from.y + radius),
	]
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in 4:
		for step: int in steps + 1:
			var at: float = -PI / 2.0 + (float(index) + float(step) / float(steps)) * PI / 2.0
			points.append(centers[index] + Vector2.from_angle(at) * radius)
	return points
