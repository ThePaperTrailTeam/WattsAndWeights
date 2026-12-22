extends TestCase
## The art of Shutters 99 and of the desk: the icons, the wallpapers, the cursors, the screen
## savers, and the things on the desk. The ids are written here, and no test reads `data/`.

const PROGRAMS: Array[String] = [
	"shop", "inventory", "finances", "models", "chat", "mail", "news", "store", "display", "bin",
	"shut_down",
]
const SCHEMES: Array[String] = ["scheme_slat", "scheme_condiment", "scheme_teal", "scheme_contrast"]
const WALLS: Array[String] = ["wall_shutter", "wall_open", "wall_brick", "wall_hill", "wall_gpu"]
const CURSORS: Array[String] = ["cursor_arrow", "cursor_big", "cursor_screwdriver"]
const SAVERS: Array[String] = ["saver_none", "saver_slats", "saver_loss"]
const DESK: Array[String] = ["desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor"]
const OTHERS: Array[String] = [
	"prog_sell", "prog_power", "prog_news", "joke_memory", "joke_registry", "joke_toolbar",
]
const SIDES: Array[float] = [16.0, 22.0, 32.0]


## An ink that draws nothing. It keeps the area and a short text of all that a picture draws.
class Trace:
	extends Ink
	var area: Rect2 = Rect2()
	var is_empty: bool = true
	var log: PackedStringArray = PackedStringArray()
	var colors: Dictionary[Color, bool] = {}

	func _init() -> void:
		super(null)

	func fill(points: PackedVector2Array, color: Color) -> void:
		_see("fill", points, 0.0, color)
		super(points, color)

	func box(rect: Rect2, color: Color) -> void:
		_see("box", Ink.corners(rect), 0.0, color)
		super(rect, color)

	func edge(points: PackedVector2Array, color: Color, width: float = Ink.THICK,
			closed: bool = true) -> void:
		_see("edge", points, width / 2.0, color)
		super(points, color, width, closed)

	func frame(rect: Rect2, color: Color, width: float = Ink.THICK) -> void:
		_see("frame", Ink.corners(rect), width / 2.0, color)
		super(rect, color, width)

	func line(from: Vector2, to: Vector2, color: Color, width: float = Ink.THIN) -> void:
		_see("line", PackedVector2Array([from, to]), width / 2.0, color)
		super(from, to, color, width)

	func disc(center: Vector2, radius: float, color: Color) -> void:
		_see("disc", PackedVector2Array([center]), radius, color)
		super(center, radius, color)

	func ring(center: Vector2, radius: float, color: Color, width: float = Ink.THIN) -> void:
		_see("ring", PackedVector2Array([center]), radius + width / 2.0, color)
		super(center, radius, color, width)

	func arc(center: Vector2, radius: float, from: float, to: float, color: Color,
			width: float = Ink.THIN) -> void:
		_see("arc", PackedVector2Array([center]), radius + width / 2.0, color)
		super(center, radius, from, to, color, width)

	func _see(kind: String, points: PackedVector2Array, more: float, color: Color) -> void:
		colors[color] = true
		var text: String = kind
		for point: Vector2 in points:
			var part: Rect2 = Rect2(point - Vector2(more, more), Vector2(more, more) * 2.0)
			area = part if is_empty else area.merge(part)
			is_empty = false
			text += " %d,%d" % [roundi(point.x * 4.0), roundi(point.y * 4.0)]
		log.append("%s %s" % [text, color.to_html()])


func _all_ids() -> Array[String]:
	var ids: Array[String] = []
	for list: Array[String] in [PROGRAMS, SCHEMES, WALLS, CURSORS, SAVERS, DESK, OTHERS]:
		ids.append_array(list)
	return ids


func _icon(id: String, side: float, scheme: OsScheme = null) -> Trace:
	var trace: Trace = Trace.new()
	OsIcons.draw(trace, id, Rect2(40.0, 30.0, side, side), scheme)
	return trace


# ------------------------------------------------------------------- the icons

func test_each_program_and_each_item_has_its_own_icon() -> void:
	var seen: Dictionary[String, String] = {}
	var plain: String = "\n".join(_icon("no such thing", 32.0).log)
	for id: String in _all_ids():
		check(OsIcons.has(id), "%s has an icon" % id)
		var text: String = "\n".join(_icon(id, 32.0).log)
		check(text != plain, "%s is not the plain window" % id)
		check(not seen.has(text), "%s and %s are different pictures" % [id, seen.get(text, "")])
		seen[text] = id
	check(not OsIcons.has("no such thing"), "an unknown id has no icon")
	check(not plain.is_empty(), "an unknown id shows the plain window")


func test_each_icon_draws_in_each_scheme_and_stays_in_its_box() -> void:
	for scheme: OsScheme in OsScheme.all():
		for id: String in _all_ids():
			for side: float in SIDES:
				var trace: Trace = _icon(id, side, scheme)
				check(trace.calls > 0, "%s draws at %d in %s" % [id, int(side), scheme.id])
				# The light line of a dark scheme can go out by a little more than one pixel.
				var box: Rect2 = Rect2(40.0, 30.0, side, side).grow(1.6)
				check(box.encloses(trace.area), "%s stays in its box at %d in %s: %s" % [
					id, int(side), scheme.id, trace.area])


func test_an_icon_uses_few_inks() -> void:
	for id: String in _all_ids():
		var count: int = _icon(id, 32.0).colors.size()
		# The outline, and three inks at most. A color scheme shows its own colors.
		var most: int = 6 if id.begins_with("scheme_") else 4
		check(count >= 2 and count <= most, "%s has %d inks" % [id, count])


func test_an_icon_has_a_light_line_on_a_dark_scheme() -> void:
	var dark: OsScheme = OsScheme.find("scheme_contrast")
	for id: String in _all_ids():
		var plain: Trace = _icon(id, 32.0)
		var same: Trace = _icon(id, 32.0, OsScheme.standard())
		var lit: Trace = _icon(id, 32.0, dark)
		equal("\n".join(same.log), "\n".join(plain.log), "%s is the same with the standard scheme" % id)
		check(lit.calls > plain.calls, "%s draws more on black" % id)
		check(lit.log[0].ends_with(dark.light.to_html()), "%s starts with the light line" % id)
		check(lit.area.encloses(plain.area) and lit.area.size.x > plain.area.size.x,
				"the light line of %s is around the picture" % id)
	for scheme: OsScheme in OsScheme.all():
		equal(OsIcons.needs_light(scheme), scheme.id == "scheme_contrast",
				"only a dark scheme gets the light line: %s" % scheme.id)


# ------------------------------------------------------------------- the wallpapers

func _wall(id: String, scheme: OsScheme, room: Vector2 = Vector2(1212.0, 513.0)) -> OsWallpaper:
	var wall: OsWallpaper = OsWallpaper.new()
	wall.id = id
	wall.scheme = scheme
	wall.size = room
	return wall


func test_each_wallpaper_draws_in_each_scheme_at_each_size() -> void:
	var seen: Dictionary[String, String] = {}
	for scheme: OsScheme in OsScheme.all():
		for id: String in WALLS:
			for room: Vector2 in [Vector2(1212.0, 513.0), Vector2(900.0, 700.0), Vector2(2200.0, 420.0)]:
				var trace: Trace = Trace.new()
				var wall: OsWallpaper = _wall(id, scheme, room)
				wall.paint(trace)
				check(trace.calls > 3, "%s draws in %s at %s" % [id, scheme.id, room])
				wall.free()
	for id: String in WALLS:
		var trace: Trace = Trace.new()
		var wall: OsWallpaper = _wall(id, OsScheme.standard())
		wall.paint(trace)
		wall.free()
		var text: String = "\n".join(trace.log)
		check(not seen.has(text), "%s and %s are different pictures" % [id, seen.get(text, "")])
		seen[text] = id


func test_an_unknown_wallpaper_is_the_closed_shutter() -> void:
	var calls: Array[int] = []
	for id: String in ["wall_shutter", "", "wall_of_sound"]:
		var trace: Trace = Trace.new()
		var wall: OsWallpaper = _wall(id, OsScheme.standard())
		wall.paint(trace)
		wall.free()
		calls.append(trace.calls)
	equal(calls[1], calls[0], "no id gives the shutter")
	equal(calls[2], calls[0], "an unknown id gives the shutter")


func test_the_name_of_an_icon_is_clear_on_each_wallpaper() -> void:
	for scheme: OsScheme in OsScheme.all():
		for id: String in WALLS:
			var wall: OsWallpaper = _wall(id, scheme)
			var grounds: Array[Color] = wall.text_grounds()
			check(not grounds.is_empty(), "%s tells the colors behind a name" % id)
			for ground: Color in grounds:
				check(is_equal_approx(ground.a, 1.0), "%s has a full color behind a name" % id)
				check(Tone.contrast(scheme.wall_text, ground) >= 4.5, "a name is clear on %s in %s: %.2f" % [
					id, scheme.id, Tone.contrast(scheme.wall_text, ground)])
			# A picture puts a plain field behind each name. The shutter is plain itself.
			equal(wall.label_ground().a > 0.0, id != "wall_shutter", "%s has a field or not" % id)
			wall.free()


# ------------------------------------------------------------------- the cursors

func test_each_cursor_is_a_small_picture_with_its_point_inside() -> void:
	for id: String in CURSORS:
		for zoom: int in [1, 2, 3]:
			var picture: Texture2D = OsCursor.image(id, zoom)
			check(picture != null, "%s has a picture" % id)
			if picture == null:
				continue
			var side: Vector2 = picture.get_size()
			check(side.x >= 8.0 and side.y >= 8.0, "%s is not too small" % id)
			check(side.x <= 128.0 and side.y <= 128.0, "%s at %d is small enough for the system" % [id, zoom])
			var spot: Vector2 = OsCursor.hot_spot(id, zoom)
			check(Rect2(Vector2.ZERO, side).has_point(spot), "the point of %s is in its picture" % id)
			var pixel: Color = picture.get_image().get_pixelv(Vector2i(spot))
			check(pixel.a > 0.9, "the point of %s is on the picture, not beside it" % id)
			equal(side, OsCursor.image(id, 1).get_size() * float(zoom), "%s grows with the screen" % id)
	check(OsCursor.image("cursor_arrow") == OsCursor.image("cursor_arrow"), "a picture is made one time")


func test_the_big_arrow_is_the_same_arrow_at_two_times_the_size() -> void:
	var small: Image = OsCursor.image("cursor_arrow").get_image()
	var big: Image = OsCursor.image("cursor_big").get_image()
	equal(big.get_size(), small.get_size() * 2, "the big arrow has two times the size")
	var is_same: bool = true
	for y: int in small.get_height():
		for x: int in small.get_width():
			is_same = is_same and small.get_pixel(x, y) == big.get_pixel(x * 2 + 1, y * 2 + 1)
	check(is_same, "the big arrow is the same arrow")
	check(OsCursor.image("cursor_screwdriver").get_image().get_data()
			!= OsCursor.image("cursor_arrow").get_image().get_data(), "the screwdriver is a different picture")


func test_a_cursor_has_a_dark_line_and_a_light_part() -> void:
	for id: String in CURSORS:
		var image: Image = OsCursor.image(id).get_image()
		var dark: int = 0
		var light: int = 0
		var soft: int = 0
		for y: int in image.get_height():
			for x: int in image.get_width():
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.01 and pixel.a < 0.99:
					soft += 1
				elif pixel.a >= 0.99 and pixel.get_luminance() < 0.1:
					dark += 1
				elif pixel.a >= 0.99 and pixel.get_luminance() > 0.5:
					light += 1
		check(dark > 10 and light > 10, "%s shows on a light and on a dark ground" % id)
		equal(soft, 0, "%s has hard edges only" % id)


func test_an_unknown_cursor_is_the_arrow() -> void:
	check(OsCursor.image("cursor_of_doom") == OsCursor.image("cursor_arrow"), "an unknown id gives the arrow")
	equal(OsCursor.hot_spot("cursor_of_doom"), OsCursor.hot_spot("cursor_arrow"), "and its point")
