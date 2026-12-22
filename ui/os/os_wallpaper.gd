class_name OsWallpaper
extends Control
## The picture behind the windows. The standard one is a closed shutter in the color of the
## scheme, where one slat hangs. The player can buy four more pictures.
##
## A picture has its own colors, so the name of an icon is not always clear on it. Thus the
## desktop puts a plain field of `label_ground` behind each name, as a PC of that time did.

const STANDARD: String = "wall_shutter"
const IDS: Array[String] = ["wall_shutter", "wall_open", "wall_brick", "wall_hill", "wall_gpu"]
const SLAT: float = 27.0
const K: Color = Tone.NIGHT_0
const WHITE: Color = Color("f4f1e6")
## The bricks, their joints, and the hole of the brick that came loose.
const BRICKS: Array[Color] = [Color("8a4b33"), Color("7c4230"), Color("965639")]
const JOINT: Color = Color("cbbfa3")
const HOLE: Color = Color("2b1b15")
const BRICK: Vector2 = Vector2(62.0, 24.0)
## The hill with the mast.
const SKY: Color = Color("4f96cf")
const CLOUD_LOW: Color = Color("c4d8e8")
const GRASS: Color = Color("4d9a4a")
const GRASS_LOW: Color = Color("3c7f3f")
const MAST: Color = Color("27323c")
## The colors of a heat camera, from cold to hot.
const HEAT: Array[Color] = [
	Color("241038"), Color("5c1f7a"), Color("a32a6a"), Color("e0702a"), Color("f4b223"),
	Color("fff0b8"),
]

var id: String = "":
	set(value):
		id = value
		queue_redraw()
var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	paint(Ink.new(self))


## The color of the plain field behind the name of an icon. It has no alpha for a picture
## that is plain itself: this one needs no field.
func label_ground() -> Color:
	if IDS.has(id) and id != STANDARD:
		return scheme.wall
	return Color(scheme.wall, 0.0)


## Each color that can lie behind the name of an icon.
func text_grounds() -> Array[Color]:
	if label_ground().a > 0.0:
		return [label_ground()]
	return [scheme.wall, _slat_color()]


func paint(ink: Ink) -> void:
	match id:
		"wall_open":
			_open(ink)
		"wall_brick":
			_brick(ink)
		"wall_hill":
			_hill(ink)
		"wall_gpu":
			_gpu(ink)
		_:
			_shutter(ink)


func _slat_color() -> Color:
	return scheme.wall.darkened(0.12)


# ------------------------------------------------------------------- the closed shutter

func _shutter(ink: Ink) -> void:
	var low: Color = _slat_color()
	ink.box(Rect2(Vector2.ZERO, size), scheme.wall)
	var y: float = 20.0
	var row: int = 0
	while y < size.y - 6.0:
		if row == 9:
			ink.fill(PackedVector2Array([
				Vector2(0.0, y), Vector2(size.x, y + 16.0), Vector2(size.x, y + 22.0),
				Vector2(0.0, y + 6.0),
			]), low)
		else:
			ink.box(Rect2(0.0, y, size.x, 6.0), low)
		y += SLAT
		row += 1
	var at: Vector2 = Vector2(216.0, size.y - 54.0)
	Shutters.mark(ink, at, 44.0)
	ink.text(ArtFonts.head_tight(), at + Vector2(44.0, 35.0), Shutters.NAME, 36, scheme.wall_text)
	ink.text(ArtFonts.sans_medium(), at + Vector2(208.0, 22.0), "Most of the slats", 13,
			scheme.wall_text)
	ink.text(ArtFonts.sans_medium(), at + Vector2(208.0, 37.0), "are there.", 13, scheme.wall_text)


# ------------------------------------------------------------------- the open shutter

## A window in a wall. Its two shutters are open, and the view is the paper of a wall.
func _open(ink: Ink) -> void:
	var wall: Color = scheme.wall
	# On a wall that is almost black, the shutters are lighter than the wall.
	var is_black: bool = Tone.contrast(K, wall) < 1.5
	var leaf: Color = wall.lightened(0.12) if is_black else wall.darkened(0.3)
	var slat: Color = wall.lightened(0.3) if is_black else wall.darkened(0.5)
	ink.box(Rect2(Vector2.ZERO, size), wall)
	var wide: float = clampf(size.y * 0.62, 180.0, 420.0)
	var view: Rect2 = Rect2(size.x * 0.62 - wide / 2.0, size.y * 0.1, wide, size.y * 0.7)
	# The shadow of the window and of its shutters: one hard shape on the wall.
	ink.box(Rect2(view.position.x - wide / 2.0 - 4.0, view.position.y + 12.0, wide * 2.0 + 28.0,
			view.size.y + 26.0), wall.darkened(0.16))
	ink.box(view.grow(10.0), K)
	ink.box(view.grow(7.0), WHITE)
	ink.box(view.grow(1.5), K)
	# The view: stripes, and one small diamond between each two stripes.
	var light: Color = Tone.PAPER_OLD
	ink.box(view, light)
	var stripe: Color = wall.lerp(light, 0.55)
	var pitch: float = view.size.x / 7.0
	for index: int in 7:
		var x: float = view.position.x + (float(index) + 0.3) * pitch
		ink.box(Rect2(x, view.position.y, pitch * 0.4, view.size.y), stripe)
		var y: float = view.position.y + (20.0 if index % 2 == 0 else 46.0)
		while y < view.end.y - 12.0:
			var middle: Vector2 = Vector2(x + pitch * 0.2, y)
			ink.fill(PackedVector2Array([
				middle + Vector2(0.0, -7.0), middle + Vector2(5.0, 0.0), middle + Vector2(0.0, 7.0),
				middle + Vector2(-5.0, 0.0),
			]), wall)
			y += 52.0
	# The bars of the window.
	for bar: Rect2 in [
		Rect2(view.get_center().x - 4.0, view.position.y, 8.0, view.size.y),
		Rect2(view.position.x, view.position.y + view.size.y * 0.42 - 4.0, view.size.x, 8.0),
	]:
		ink.box(bar.grow(1.5), K)
		ink.box(bar, WHITE)
	# The two shutters. The right one hangs on one hinge.
	var half: Vector2 = Vector2(wide / 2.0 - 6.0, view.size.y + 8.0)
	_leaf(ink, Rect2(view.position.x - 12.0 - half.x, view.position.y - 4.0, half.x, half.y), leaf, slat)
	var right: Rect2 = Rect2(view.end.x + 12.0, view.position.y - 4.0, half.x, half.y)
	ink.tilt(right.position, 4.0)
	_leaf(ink, right, leaf, slat)
	ink.upright()
	var sill: Rect2 = Rect2(view.position.x - 22.0, view.end.y + 10.0, view.size.x + 44.0, 12.0)
	ink.box(sill.grow(1.5), K)
	ink.box(sill, WHITE)


func _leaf(ink: Ink, rect: Rect2, color: Color, slat: Color) -> void:
	ink.box(rect.grow(1.5), K)
	ink.box(rect, color)
	var y: float = rect.position.y + 10.0
	while y < rect.end.y - 10.0:
		ink.box(Rect2(rect.position.x + 8.0, y, rect.size.x - 16.0, 5.0), slat)
		y += 13.0


# ------------------------------------------------------------------- the bricks

## A wall of bricks. One brick came loose.
func _brick(ink: Ink) -> void:
	ink.box(Rect2(Vector2.ZERO, size), JOINT)
	var pitch: Vector2 = BRICK + Vector2(4.0, 4.0)
	var rows: int = ceili(size.y / pitch.y) + 1
	var loose: Vector2i = Vector2i(roundi(size.x * 0.68 / pitch.x), roundi(size.y * 0.42 / pitch.y))
	for row: int in rows:
		var x: float = -pitch.x * (0.5 if row % 2 == 1 else 0.0)
		var column: int = 0
		while x < size.x:
			var rect: Rect2 = Rect2(Vector2(x, float(row) * pitch.y - 8.0), BRICK)
			if Vector2i(column, row) == loose:
				ink.box(rect.grow(2.0), HOLE)
			else:
				ink.box(rect, BRICKS[posmod(row * 5 + column * 3 + (row * column) % 4, 7) % 3])
			x += pitch.x
			column += 1
	# The loose brick hangs out of its hole.
	var hole: Rect2 = Rect2(Vector2(float(loose.x) * pitch.x - pitch.x * (0.5 if loose.y % 2 == 1 else 0.0),
			float(loose.y) * pitch.y - 8.0), BRICK)
	var brick: Rect2 = Rect2(hole.position + Vector2(10.0, 9.0), BRICK)
	ink.tilt(brick.position, 9.0)
	ink.box(Rect2(brick.position + Vector2(5.0, 6.0), BRICK), Color(HOLE, 0.5))
	ink.box(brick.grow(1.5), K)
	ink.box(brick, BRICKS[2])
	ink.box(Rect2(brick.position.x, brick.end.y - 5.0, brick.size.x, 5.0), BRICKS[1])
	ink.upright()


# ------------------------------------------------------------------- the hill

## Our own hill: a round one, with a phone mast on its top. The mast is the subject.
func _hill(ink: Ink) -> void:
	ink.box(Rect2(Vector2.ZERO, size), SKY)
	_cloud(ink, Vector2(size.x * 0.2, size.y * 0.22), 1.3)
	_cloud(ink, Vector2(size.x * 0.86, size.y * 0.34), 1.0)
	_cloud(ink, Vector2(size.x * 0.42, size.y * 0.5), 0.7)
	# A low hill behind, and the hill of the mast.
	ink.fill(Ink.oval(Vector2(size.x * 0.16, size.y * 1.02), Vector2(size.x * 0.34, size.y * 0.3),
			PI, TAU, 32), GRASS_LOW)
	var center: Vector2 = Vector2(size.x * 0.6, size.y * 1.12)
	var radius: Vector2 = Vector2(size.x * 0.4, size.y * 0.6)
	var dome: PackedVector2Array = Ink.oval(center, radius, PI, TAU, 48)
	ink.fill(dome, GRASS)
	# The side of the hill away from the sun: one hard shape with a round edge.
	var shade: PackedVector2Array = Ink.oval(center, radius, -PI * 0.4, 0.0, 16)
	var from: Vector2 = Vector2(center.x + radius.x * 0.5, center.y)
	var bend: Vector2 = Vector2(center.x + radius.x * 0.62, shade[0].y + radius.y * 0.3)
	for step: int in 13:
		var part: float = float(step) / 12.0
		shade.append(from.lerp(bend, part).lerp(bend.lerp(shade[0], part), part))
	ink.fill(shade, GRASS_LOW)
	ink.edge(dome, K, 2.5, false)
	var top: Vector2 = Vector2(center.x, center.y - radius.y)
	for tuft: int in 9:
		var at: Vector2 = Vector2(center.x + radius.x * (-0.7 + float(tuft) * 0.13),
				top.y + radius.y * (0.32 + 0.2 * float((tuft * 5) % 4)))
		if at.y < size.y - 6.0:
			ink.line(at, at + Vector2(-4.0, -9.0), GRASS_LOW, 2.0)
			ink.line(at, at + Vector2(4.0, -8.0), GRASS_LOW, 2.0)
	_mast(ink, top, minf(size.y * 0.44, top.y - 14.0))
	_sheep(ink, center + Vector2(-radius.x * 0.42, -radius.y * 0.83))


func _cloud(ink: Ink, at: Vector2, zoom: float) -> void:
	for part: Rect2 in [
		Rect2(-60.0, 0.0, 120.0, 18.0), Rect2(-40.0, -14.0, 66.0, 14.0), Rect2(-14.0, -26.0, 34.0, 12.0),
	]:
		ink.box(Rect2(at + part.position * zoom, part.size * zoom), WHITE)
	ink.box(Rect2(at + Vector2(-60.0, 13.0) * zoom, Vector2(120.0, 5.0) * zoom), CLOUD_LOW)


## `foot` is the middle of the mast on the ground.
func _mast(ink: Ink, foot: Vector2, high: float) -> void:
	var head: Vector2 = foot + Vector2(0.0, -high)
	# The hut of the mast, and the fence around it.
	var hut: Rect2 = Rect2(foot + Vector2(26.0, -24.0), Vector2(34.0, 26.0))
	ink.box(hut.grow(1.5), K)
	ink.box(hut, Tone.STEEL)
	ink.box(Rect2(hut.position + Vector2(6.0, 8.0), Vector2(10.0, 18.0)), Tone.STEEL_LOW)
	for post: int in 8:
		var x: float = foot.x - 66.0 + float(post) * 20.0
		ink.line(Vector2(x, foot.y + 6.0), Vector2(x, foot.y - 12.0), K, 2.0)
	ink.line(foot + Vector2(-66.0, -8.0), foot + Vector2(74.0, -8.0), K, 1.5)
	ink.line(foot + Vector2(-66.0, -2.0), foot + Vector2(74.0, -2.0), K, 1.5)
	# The two legs, and the braces between them.
	var steps: int = 7
	for step: int in steps:
		var low: float = float(step) / float(steps)
		var up: float = float(step + 1) / float(steps)
		var a: Vector2 = foot.lerp(head, low) + Vector2(lerpf(20.0, 5.0, low), 0.0)
		var b: Vector2 = foot.lerp(head, low) - Vector2(lerpf(20.0, 5.0, low), 0.0)
		var c: Vector2 = foot.lerp(head, up) + Vector2(lerpf(20.0, 5.0, up), 0.0)
		var d: Vector2 = foot.lerp(head, up) - Vector2(lerpf(20.0, 5.0, up), 0.0)
		ink.line(a, d, MAST, 1.6)
		ink.line(b, c, MAST, 1.6)
		ink.line(c, d, MAST, 1.6)
		ink.line(a, c, MAST, 3.0)
		ink.line(b, d, MAST, 3.0)
	# The antennas, the dish, and the warning light.
	for side: float in [-1.0, 1.0]:
		var panel: Rect2 = Rect2(head + Vector2(side * 13.0 - 4.0, high * 0.06), Vector2(8.0, high * 0.16))
		ink.line(Vector2(head.x, panel.get_center().y), panel.get_center(), MAST, 2.0)
		ink.box(panel.grow(1.5), K)
		ink.box(panel, WHITE)
		for wave: int in 2:
			var reach: float = 26.0 + float(wave) * 14.0
			ink.arc(Vector2(head.x + side * 16.0, head.y + high * 0.14), reach, -0.5 if side > 0.0 else PI - 0.5,
					0.5 if side > 0.0 else PI + 0.5, WHITE, 2.5)
	var dish: Vector2 = head + Vector2(-13.0, high * 0.36)
	ink.disc(dish, 9.5, K)
	ink.disc(dish, 8.0, WHITE)
	ink.disc(dish, 2.0, K)
	ink.line(head, head + Vector2(0.0, -12.0), MAST, 2.0)
	ink.disc(head + Vector2(0.0, -13.0), 5.0, K)
	ink.disc(head + Vector2(0.0, -13.0), 3.5, Tone.RED)


## A sheep that looks at the mast. `at` is the place of its feet.
func _sheep(ink: Ink, at: Vector2) -> void:
	for leg: float in [4.0, 9.0, 18.0, 23.0]:
		ink.line(at + Vector2(leg, 0.0), at + Vector2(leg, -9.0), K, 2.0)
	var body: Rect2 = Rect2(at + Vector2(0.0, -24.0), Vector2(28.0, 17.0))
	ink.box(body.grow(1.5), K)
	ink.box(body, WHITE)
	ink.box(Rect2(at + Vector2(24.0, -29.0), Vector2(11.0, 11.0)), K)
	ink.box(Rect2(at + Vector2(31.0, -26.0), Vector2(2.0, 2.0)), WHITE)


# ------------------------------------------------------------------- the warm card

## A graphics card, as a heat camera shows it. Each temperature is one flat color.
func _gpu(ink: Ink) -> void:
	ink.box(Rect2(Vector2.ZERO, size), HEAT[0])
	var card: Rect2 = Rect2(size.x * 0.29, size.y * 0.25, size.x * 0.52, size.y * 0.46)
	var hot: Vector2 = card.position + card.size * Vector2(0.56, 0.5)
	# The warm air above the card, and the bracket, which is cold.
	ink.fill(PackedVector2Array([
		card.position + Vector2(card.size.x * 0.2, 0.0), card.position + Vector2(card.size.x * 0.9, 0.0),
		card.position + Vector2(card.size.x * 0.8, -size.y * 0.13),
		card.position + Vector2(card.size.x * 0.34, -size.y * 0.13),
	]), HEAT[1])
	var bracket: Rect2 = Rect2(card.position.x - 20.0, card.position.y - 16.0, 20.0, card.size.y + 40.0)
	ink.box(bracket.grow(2.0), K)
	ink.box(bracket, HEAT[1])
	ink.box(card.grow(3.0), K)
	ink.box(card, HEAT[2])
	var reach: Array[Vector2] = [Vector2(0.4, 0.46), Vector2(0.27, 0.36), Vector2(0.12, 0.2)]
	for step: int in 3:
		ink.fill(Ink.oval(hot, card.size * reach[step], 0.0, TAU, 40), HEAT[3 + step])
	# The fans turn, so they are colder than the metal below them.
	var radius: float = card.size.y * 0.37
	for fan: int in 3:
		var middle: Vector2 = card.position + Vector2(card.size.x * (0.19 + float(fan) * 0.31), card.size.y * 0.5)
		ink.ring(middle, radius, K, 3.0)
		for blade: int in 7:
			var way: Vector2 = Vector2.from_angle(float(blade) * TAU / 7.0 + float(fan))
			ink.line(middle + way * radius * 0.28, middle + way.rotated(0.5) * radius * 0.9, K, 2.5)
		ink.disc(middle, radius * 0.26, K)
		ink.disc(middle, radius * 0.26 - 2.5, HEAT[2] if fan != 1 else HEAT[3])
	# The contacts of the slot, and the two power cables.
	var pins: Rect2 = Rect2(card.position.x + card.size.x * 0.1, card.end.y + 3.0, card.size.x * 0.34, 12.0)
	ink.box(pins.grow(2.0), K)
	ink.box(pins, HEAT[3])
	for cable: int in 2:
		var x: float = card.end.x - 60.0 + float(cable) * 18.0
		ink.line(Vector2(x, card.position.y - 3.0), Vector2(x + 24.0, 0.0), K, 9.0)
		ink.line(Vector2(x, card.position.y - 3.0), Vector2(x + 24.0, 0.0), HEAT[2], 5.0)
	# What the camera adds: the cross on the hot place, the number, and the scale.
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ink.line(hot + way * 6.0, hot + way * 20.0, K, 2.5)
	ink.frame(Rect2(hot - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), K, 1.5)
	var scale: Rect2 = Rect2(size.x - 46.0, size.y * 0.16, 16.0, size.y * 0.62)
	ink.box(scale.grow(2.0), WHITE)
	for step: int in 6:
		ink.box(Rect2(scale.position.x, scale.position.y + scale.size.y * float(5 - step) / 6.0,
				scale.size.x, scale.size.y / 6.0 + 0.5), HEAT[step])
	ink.text_right(ArtFonts.typed_bold(), Vector2(scale.end.x, scale.position.y - 8.0), "84", 14, WHITE)
	ink.text_right(ArtFonts.typed_bold(), Vector2(scale.end.x, scale.end.y + 18.0), "21", 14, WHITE)
	var note: Vector2 = Vector2(card.end.x - 150.0, card.end.y + 54.0)
	ink.text(ArtFonts.typed_bold(), note, "84.0 °C", 30, WHITE)
	_heart(ink, note + Vector2(-26.0, -11.0), 9.0)


func _heart(ink: Ink, at: Vector2, side: float) -> void:
	ink.fill(PackedVector2Array([
		at + Vector2(0.0, side), at + Vector2(-side, -side * 0.1), at + Vector2(-side, -side * 0.7),
		at + Vector2(-side * 0.5, -side), at + Vector2(0.0, -side * 0.5), at + Vector2(side * 0.5, -side),
		at + Vector2(side, -side * 0.7), at + Vector2(side, -side * 0.1),
	]), HEAT[5])
