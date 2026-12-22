class_name PaperArt
extends RefCounted
## The worn look of the paper style: the picture of a sheet with fibers and soft creases,
## the tape, the shadow of a sheet on the thing behind it, a frame that a pen drew, and
## the stroke of a marker. All pictures are made in code, one time. Each function draws
## on a canvas item, and it changes no text.

## The side of the picture of a sheet, in pixels of the game.
const SIDE: int = 512

static var _sheet: Texture2D
static var _level: float = 1.0
static var _shadow: Texture2D


## The picture of a sheet: almost white, with patches, fibers, and three soft creases. A
## caller gives it the color of the paper.
static func sheet_picture() -> Texture2D:
	if _sheet != null:
		return _sheet
	var patches: FastNoiseLite = FastNoiseLite.new()
	patches.seed = 12
	patches.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	patches.frequency = 1.0 / 120.0
	patches.fractal_octaves = 4
	var image: Image = patches.get_image(SIDE, SIDE)
	image.convert(Image.FORMAT_RGBA8)
	# The patches are weak: the picture stays near to white, so the text keeps its contrast.
	var white: Image = Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	white.fill(Color(1.0, 1.0, 1.0, 0.93))
	image.blend_rect(white, Rect2i(0, 0, SIDE, SIDE), Vector2i.ZERO)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1999
	for fiber: int in 1100:
		var at: Vector2 = Vector2(rng.randf_range(0.0, float(SIDE)), rng.randf_range(0.0, float(SIDE)))
		var way: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
		var tone: float = rng.randf_range(0.95, 0.985) if fiber % 4 != 0 else 1.02
		for step: int in rng.randi_range(4, 16):
			_tint(image, at, tone)
			way = way.rotated(rng.randf_range(-0.2, 0.2))
			at += way
	# A person folded the sheet: two creases across it, and one from the top to the bottom.
	for crease: PackedVector2Array in [
		PackedVector2Array([Vector2(0.0, 0.36), Vector2(1.0, 0.345)]), PackedVector2Array([Vector2(0.0, 0.71), Vector2(1.0, 0.725)]),
		PackedVector2Array([Vector2(0.47, 0.0), Vector2(0.485, 1.0)]),
	]:
		var from: Vector2 = crease[0] * float(SIDE)
		var to: Vector2 = crease[1] * float(SIDE)
		var across: Vector2 = (to - from).normalized().orthogonal()
		for step: int in int(from.distance_to(to)):
			var at: Vector2 = from.lerp(to, float(step) / from.distance_to(to)) + across * sin(float(step) * 0.04) * 1.2
			_tint(image, at - across, 1.02)
			_tint(image, at, 1.03)
			_tint(image, at + across, 0.94)
			_tint(image, at + across * 2.0, 0.965)
			_tint(image, at + across * 3.0, 0.985)
	# The mean of the picture. A caller divides the color of the paper by it, so the paper
	# as a whole keeps its color, and each text keeps its contrast.
	var sum: float = 0.0
	for y: int in range(0, SIDE, 4):
		for x: int in range(0, SIDE, 4):
			sum += image.get_pixel(x, y).get_luminance()
	_level = sum / float((SIDE / 4) * (SIDE / 4))
	image.generate_mipmaps()
	_sheet = ImageTexture.create_from_image(image)
	return _sheet


## The mean light of the picture of a sheet, from 0 to 1.
static func sheet_level() -> float:
	sheet_picture()
	return _level


## The color to draw the picture of a sheet with, so that the paper has the color `face`.
static func sheet_tone(face: Color) -> Color:
	var level: float = sheet_level()
	return Color(minf(face.r / level, 1.0), minf(face.g / level, 1.0), minf(face.b / level, 1.0), face.a)


## The picture of a strip of old masking tape with torn ends. It is the tape of the room.
static func tape_picture() -> Texture2D:
	return WorldMats.masking_tape().albedo_texture


## A soft dark spot: the shadow of a sheet, for a picture in nine parts.
static func shadow_picture() -> Texture2D:
	if _shadow != null:
		return _shadow
	var side: int = 48
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var edge: float = float(mini(mini(x, side - 1 - x), mini(y, side - 1 - y))) / 16.0
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, smoothstep(0.0, 1.0, edge)))
	_shadow = ImageTexture.create_from_image(image)
	return _shadow


## Draws a sheet of paper in a rectangle: its shadow on the thing behind it, the paper
## with edges that are not exactly straight, and its fibers and creases. `lift` is how
## far the sheet is from the thing behind it: a larger value gives a wider shadow.
static func sheet(item: RID, rect: Rect2, face: Color, lift: float = 1.0) -> void:
	if rect.size.x < 8.0 or rect.size.y < 8.0:
		return
	# The shadow is thin at the top, where the tape holds the sheet, and wide below it.
	var shade: Rect2 = Rect2(rect.position + Vector2(-6.0 + 3.0 * lift, -4.0 + 5.0 * lift), rect.size + Vector2(12.0, 10.0 + 6.0 * lift))
	RenderingServer.canvas_item_add_nine_patch(item, shade, Rect2(0.0, 0.0, 48.0, 48.0), shadow_picture().get_rid(),
			Vector2(16.0, 16.0), Vector2(16.0, 16.0), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, Color(1.0, 1.0, 1.0, 0.55))
	var points: PackedVector2Array = edge_points(rect)
	var scale: float = maxf(1.0, maxf(rect.size.x, rect.size.y) / float(SIDE))
	var places: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		places.append((point - rect.position) / (float(SIDE) * scale))
	RenderingServer.canvas_item_add_polygon(item, points, PackedColorArray([sheet_tone(face)]), places, sheet_picture().get_rid())
	# The thickness of the paper: a thin dark line at its low side and at its right side.
	var low: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		if point.y > rect.end.y - 2.0 or point.x > rect.end.x - 2.0:
			low.append(point)
	if low.size() >= 2:
		RenderingServer.canvas_item_add_polyline(item, low, PackedColorArray([Color(0.0, 0.0, 0.0, 0.22)]), 1.0, true)


## The edge of a sheet in a rectangle, as a ring of points. The edge is not exactly
## straight, and each corner is a little round, as paper that hands used.
static func edge_points(rect: Rect2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var corners: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	for side: int in 4:
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % 4]
		var inward: Vector2 = (to - from).normalized().orthogonal() * -1.0
		var steps: int = maxi(int(from.distance_to(to) / 46.0), 2)
		for step: int in steps:
			var part: float = (float(step) + 0.12) / float(steps) if step == 0 else float(step) / float(steps)
			var wave: float = _wave(float(side) * 31.0 + float(step) * 7.3 + rect.size.x * 0.37)
			# A corner is cut by a pixel and a half. The rest of the edge moves by less than one pixel.
			var cut: float = 1.5 if step == 0 else 0.0
			out.append(from.lerp(to, part) + inward * (0.75 * (wave + 1.0) + cut))
		out.append(from.lerp(to, 1.0 - 0.12 / float(steps)) + inward * 1.5)
	return out


## Draws a strip of tape with its middle at a point. `turn` is its angle in degrees.
static func tape(item: RID, middle: Vector2, size: Vector2, turn: float) -> void:
	var turned: Transform2D = Transform2D(deg_to_rad(turn), middle)
	RenderingServer.canvas_item_add_set_transform(item, turned)
	RenderingServer.canvas_item_add_rect(item, Rect2(-size / 2.0 + Vector2(1.0, 2.5), size - Vector2(2.0, 0.0)), Color(0.0, 0.0, 0.0, 0.16))
	RenderingServer.canvas_item_add_texture_rect(item, Rect2(-size / 2.0, size), tape_picture().get_rid(), false, Color(1.0, 1.0, 1.0, 0.94))
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)


## Draws a box that a person drew with a pen and a ruler: each line goes a little too
## far at its ends, and no line is exactly level.
static func pen_frame(item: RID, rect: Rect2, color: Color, width: float = 1.4) -> void:
	var key: float = rect.size.x * 0.61 + rect.size.y * 1.37
	var over: float = 2.5
	var a: Vector2 = rect.position
	var b: Vector2 = Vector2(rect.end.x, rect.position.y)
	var c: Vector2 = rect.end
	var d: Vector2 = Vector2(rect.position.x, rect.end.y)
	var lines: Array[PackedVector2Array] = [PackedVector2Array([a, b]), PackedVector2Array([b, c]), PackedVector2Array([d, c]), PackedVector2Array([a, d])]
	for index: int in lines.size():
		var from: Vector2 = lines[index][0]
		var to: Vector2 = lines[index][1]
		var along: Vector2 = (to - from).normalized()
		var slip: Vector2 = along.orthogonal() * 0.6
		RenderingServer.canvas_item_add_line(item, from - along * over * (1.0 + 0.5 * _wave(key + float(index))) + slip * _wave(key * 1.3 + float(index)),
				to + along * over * (1.0 + 0.5 * _wave(key * 0.7 + float(index) * 3.0)) + slip * _wave(key * 2.1 + float(index) * 5.0), color, width, true)


## Draws the stroke of a marker in a rectangle: its two ends are not straight, and the
## paper shows through it a little.
static func marker(item: RID, rect: Rect2, color: Color) -> void:
	var key: float = rect.size.x * 0.43 + rect.size.y
	var inside: Rect2 = rect.grow(-1.5)
	var points: PackedVector2Array = PackedVector2Array()
	var steps: int = 5
	for step: int in steps + 1:
		var part: float = float(step) / float(steps)
		points.append(Vector2(inside.end.x + 1.5 * _wave(key + float(step) * 2.1), lerpf(inside.position.y, inside.end.y, part)))
	for step: int in steps + 1:
		var part: float = 1.0 - float(step) / float(steps)
		points.append(Vector2(inside.position.x + 1.5 * _wave(key * 1.9 + float(step) * 3.3), lerpf(inside.position.y, inside.end.y, part)))
	RenderingServer.canvas_item_add_polygon(item, points, PackedColorArray([Color(color, color.a * 0.88)]))
	# Two passes of the marker lie one on the other in the middle: a darker band.
	RenderingServer.canvas_item_add_rect(item, Rect2(inside.position.x + 2.0, inside.position.y + inside.size.y * 0.42, inside.size.x - 4.0, inside.size.y * 0.2), Color(color.darkened(0.12), 0.35))


## A number from -1 to 1 that changes from key to key, and is the same each time.
static func _wave(key: float) -> float:
	return sin(key * 12.9898) * cos(key * 4.1414 + 1.7)


static func _tint(image: Image, at: Vector2, tone: float) -> void:
	var cell: Vector2i = Vector2i(at.round())
	if cell.x < 0 or cell.y < 0 or cell.x >= image.get_width() or cell.y >= image.get_height():
		return
	var old: Color = image.get_pixelv(cell)
	image.set_pixelv(cell, Color(clampf(old.r * tone, 0.0, 1.0), clampf(old.g * tone, 0.0, 1.0), clampf(old.b * tone, 0.0, 1.0), old.a))
