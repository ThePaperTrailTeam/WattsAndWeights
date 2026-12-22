extends TestCase
## The art of Shutters 99 and of the desk: the icons, the wallpapers, the cursors, the screen
## savers, and the things on the desk. The ids are written here, and no test reads `data/`.

const PROGRAMS: Array[String] = [
	"shop", "inventory", "finances", "models", "chat", "mail", "news", "store", "jobs", "goals", "display",
	"bin", "shut_down",
]
const SCHEMES: Array[String] = ["scheme_slat", "scheme_condiment", "scheme_teal", "scheme_contrast"]
const WALLS: Array[String] = ["wall_shutter", "wall_open", "wall_brick", "wall_hill", "wall_gpu"]
const CURSORS: Array[String] = ["cursor_arrow", "cursor_big", "cursor_screwdriver"]
const SAVERS: Array[String] = ["saver_none", "saver_slats", "saver_loss"]
const DESK: Array[String] = ["desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor"]
const OTHERS: Array[String] = [
	"prog_sell", "prog_power", "prog_news", "joke_memory", "joke_registry", "joke_toolbar",
]
const GARAGE: Array[String] = [
	"garage_fan", "garage_vent", "garage_rackfans", "garage_ac", "garage_circuit",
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
	for list: Array[String] in [PROGRAMS, SCHEMES, WALLS, CURSORS, SAVERS, DESK, OTHERS, GARAGE]:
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
		equal(OsIcons.needs_light(scheme.face), scheme.id == "scheme_contrast",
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


# ------------------------------------------------------------------- the screen savers

## A saver on a screen of the test. The screen takes the place of the desktop.
func _saver(id: String) -> OsSaver:
	var screen: Control = Control.new()
	screen.size = Vector2(1212.0, 543.0)
	var saver: OsSaver = OsSaver.new()
	saver.id = id
	saver.size = screen.size
	screen.add_child(saver)
	return saver


func _key() -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_A
	event.pressed = true
	return event


func _move(by: Vector2) -> InputEventMouseMotion:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = by
	return event


func _click() -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func _drop(saver: OsSaver) -> void:
	saver.get_parent().free()


func test_a_saver_starts_after_one_minute_with_no_input() -> void:
	equal(OsSaver.WAIT, 60.0, "the saver waits one minute")
	for id: String in ["saver_slats", "saver_loss"]:
		var saver: OsSaver = _saver(id)
		saver.advance(59.0)
		check(not saver.is_on, "%s is off before the minute ends" % id)
		equal(saver.mouse_filter, Control.MOUSE_FILTER_IGNORE, "a saver that is off lets the pointer through")
		saver.advance(1.5)
		check(saver.is_on, "%s starts after the minute" % id)
		equal(saver.mouse_filter, Control.MOUSE_FILTER_STOP, "a saver that is on covers the screen")
		_drop(saver)


func test_no_saver_never_starts() -> void:
	for id: String in ["saver_none", "", "saver_of_tears"]:
		var saver: OsSaver = _saver(id)
		saver.advance(4000.0)
		check(not saver.is_on, "the id '%s' starts no saver" % id)
		_drop(saver)


func test_each_input_starts_the_minute_again() -> void:
	var events: Array[InputEvent] = [_key(), _move(Vector2(3.0, 0.0)), _click()]
	for event: InputEvent in events:
		var saver: OsSaver = _saver("saver_slats")
		saver.advance(50.0)
		check(not saver.take(event), "the saver does not take an input while it is off")
		saver.advance(50.0)
		check(not saver.is_on, "the minute starts again after %s" % event.get_class())
		saver.advance(11.0)
		check(saver.is_on, "the saver starts one minute after the last input")
		_drop(saver)
	# The engine sends a move of zero when a control comes below the pointer.
	var saver: OsSaver = _saver("saver_slats")
	saver.advance(50.0)
	saver.take(_move(Vector2.ZERO))
	saver.advance(11.0)
	check(saver.is_on, "a move of zero is not an input")
	check(not saver.take(_move(Vector2.ZERO)), "and it does not end the saver")
	check(saver.is_on, "the saver stays on")
	_drop(saver)


func test_an_input_ends_the_saver_and_does_nothing_else() -> void:
	var events: Array[InputEvent] = [_key(), _move(Vector2(0.0, -2.0)), _click()]
	for event: InputEvent in events:
		var saver: OsSaver = _saver("saver_loss")
		saver.advance(61.0)
		check(saver.take(event), "the saver takes the input that ends it: %s" % event.get_class())
		check(not saver.is_on, "the input ends the saver")
		check(not saver.take(event), "the next input goes to the screen")
		saver.advance(59.0)
		check(not saver.is_on, "the minute starts again")
		_drop(saver)


func test_a_saver_runs_only_on_a_screen_that_shows() -> void:
	var saver: OsSaver = _saver("saver_slats")
	var screen: Control = saver.get_parent()
	# The player is in a different scene, or the breaker tripped.
	screen.visible = false
	saver.advance(500.0)
	check(not saver.is_on, "the saver does not start on a screen that is hidden")
	screen.visible = true
	saver.advance(59.0)
	check(not saver.is_on, "the minute starts when the screen shows again")
	saver.advance(2.0)
	check(saver.is_on, "the saver starts")
	screen.visible = false
	saver.advance(0.1)
	check(not saver.is_on, "a screen that goes dark ends the saver")
	_drop(saver)


func test_a_change_of_the_saver_ends_the_old_one() -> void:
	var saver: OsSaver = _saver("saver_slats")
	saver.advance(61.0)
	saver.id = "saver_loss"
	check(not saver.is_on, "a new saver starts with a new minute")
	saver.show_now()
	check(saver.is_on, "the settings can show a saver at once")
	check(saver.take(_key()), "and an input ends it")
	_drop(saver)


func test_each_saver_draws_in_each_scheme_at_each_time() -> void:
	for scheme: OsScheme in OsScheme.all():
		for id: String in SAVERS:
			var saver: OsSaver = _saver(id)
			saver.scheme = scheme
			var off: Trace = Trace.new()
			saver.paint(off)
			equal(off.calls, 0, "%s draws nothing while it is off" % id)
			saver.show_now()
			for seconds: float in [0.0, 0.4, 7.0, 95.0, 3600.0, 90000.0]:
				saver.seconds = seconds
				var trace: Trace = Trace.new()
				saver.paint(trace)
				if id == "saver_none":
					equal(trace.calls, 0, "no saver draws nothing")
					continue
				check(trace.calls > 5, "%s draws at %s s in %s" % [id, seconds, scheme.id])
				check(trace.calls < 400, "%s is a small picture: %d calls" % [id, trace.calls])
				check(trace.log[0].begins_with("box 0,0"), "%s covers the screen first" % id)
				var bright: bool = false
				for color: Color in trace.colors:
					bright = bright or Tone.contrast(color, Color.BLACK) >= 4.5
				check(bright, "%s shows on the black screen in %s" % [id, scheme.id])
			_drop(saver)


func test_a_saver_moves() -> void:
	for id: String in ["saver_slats", "saver_loss"]:
		var saver: OsSaver = _saver(id)
		saver.show_now()
		var first: Trace = Trace.new()
		saver.paint(first)
		saver.advance(0.5)
		var next: Trace = Trace.new()
		saver.paint(next)
		check("\n".join(first.log) != "\n".join(next.log), "%s moves in half a second" % id)
		near(saver.seconds, 0.5, 0.001, "the saver counts its own time")
		_drop(saver)


func test_the_loss_never_goes_up_for_long() -> void:
	# The curve has noise. Over each 200 steps, it is lower at the end than at the start.
	var step: float = 0.0
	while step < 400000.0:
		check(OsSaver.loss_at(step + 200.0) < OsSaver.loss_at(step), "the loss goes down at step %d" % int(step))
		step += 1700.0
	check(OsSaver.loss_at(0.0) > OsSaver.loss_at(1.0e7), "it goes down for ever")


# ------------------------------------------------------------------- the desk

const ROOMS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1280.0, 960.0), Vector2(1720.0, 720.0)]
## The things that stand on the desk at the computer. The chair is not one of them: the
## player sits in it.
const ON_DESK: Array[String] = ["desk_plant", "desk_coffee", "desk_monitor"]


func _desk(items: Array[String], room: Vector2 = ROOMS[0], is_dark: bool = false) -> Trace:
	var art: DeskArt = DeskArt.new()
	art.size = room
	art.items = items
	art.is_dark = is_dark
	var trace: Trace = Trace.new()
	art.paint(trace)
	art.free()
	return trace


func test_the_desk_with_no_item_has_a_mug_a_keyboard_and_a_mouse() -> void:
	var art: DeskArt = DeskArt.new()
	art.size = ROOMS[0]
	equal(art.things(), ["mug", "keyboard", "mouse"] as Array[String], "the plain desk")
	art.items = ["desk_keyboard"]
	equal(art.things(), ["mug", "desk_keyboard", "mouse"] as Array[String], "the loud keyboard replaces the quiet one")
	art.items = ["desk_chair", "prog_power", "wall_hill", "no such thing"]
	equal(art.things(), ["mug", "keyboard", "mouse"] as Array[String],
			"the chair, a program, a look, and an unknown id are not on the desk")
	var all: Array[String] = []
	all.assign(DESK)
	all.reverse()
	art.items = all
	equal(art.things(), ["mug", "desk_keyboard", "mouse", "desk_plant", "desk_coffee", "desk_monitor"] as Array[String],
			"a full desk, in the same order for each order of the purchases")
	art.free()


func test_each_thing_on_the_desk_has_its_own_place() -> void:
	var names: Array[String] = ["mug", "keyboard", "desk_keyboard", "mouse"]
	names.append_array(ON_DESK)
	for room: Vector2 in ROOMS:
		var glass: Rect2 = DeskArt.screen_rect(room)
		for name: String in names:
			var place: Rect2 = DeskArt.place(name, room)
			check(place.size.x > 20.0 and place.size.y > 20.0, "%s has a place at %s" % [name, room])
			check(not place.intersects(glass), "%s does not cover the screen at %s" % [name, room])
			check(place.position.y < room.y and place.end.x > 0.0 and place.position.x < room.x,
					"%s is in the picture at %s" % [name, room])
			for other: String in names:
				var is_pair: bool = name.ends_with("keyboard") and other.ends_with("keyboard")
				if other != name and not is_pair:
					check(not place.intersects(DeskArt.place(other, room)),
							"%s and %s do not overlap at %s" % [name, other, room])
		equal(DeskArt.place("keyboard", room), DeskArt.place("desk_keyboard", room),
				"the two keyboards have the same place")
		equal(DeskArt.place("desk_chair", room), Rect2(), "the chair has no place at the computer")
		# The second monitor is partly out of the picture, at the right side.
		var second: Rect2 = DeskArt.place("desk_monitor", room)
		check(second.end.x > room.x + 20.0 and second.position.x > room.x * 0.75,
				"the second monitor is partly out of the picture at %s" % room)
		check(second.position.x < room.x - 100.0, "a large part of the second monitor shows at %s" % room)


func test_each_item_draws_at_its_place_on_the_desk() -> void:
	for room: Vector2 in ROOMS:
		var plain: Trace = _desk([], room)
		check(plain.calls > 20, "the plain desk draws")
		for id: String in ON_DESK:
			var trace: Trace = _desk([id], room)
			check(trace.calls > plain.calls + 5, "%s adds a picture at %s" % [id, room])
			var added: Rect2 = _added(plain, trace)
			var place: Rect2 = DeskArt.place(id, room)
			check(place.grow(2.0).encloses(added), "%s stays in its place at %s: %s in %s" % [id, room, added, place])
			check(added.size.x > place.size.x * 0.5, "%s fills its place" % id)
		var loud: Trace = _desk(["desk_keyboard"], room)
		check("\n".join(loud.log) != "\n".join(plain.log), "the loud keyboard is a different picture")
		check(DeskArt.place("desk_keyboard", room).grow(2.0).encloses(_added(plain, loud)),
				"the loud keyboard stays in the place of the keyboard at %s" % room)
		equal("\n".join(_desk(["desk_chair"], room).log), "\n".join(plain.log), "the chair changes nothing here")


## The area of the lines that only the second picture has.
func _added(before: Trace, after: Trace) -> Rect2:
	var known: Dictionary[String, bool] = {}
	for line: String in before.log:
		known[line] = true
	var area: Rect2 = Rect2()
	var is_first: bool = true
	for line: String in after.log:
		if known.has(line):
			continue
		var fields: PackedStringArray = line.split(" ")
		for index: int in range(1, fields.size() - 1):
			var pair: PackedStringArray = fields[index].split(",")
			var point: Vector2 = Vector2(pair[0].to_float(), pair[1].to_float()) / 4.0
			area = Rect2(point, Vector2.ZERO) if is_first else area.expand(point)
			is_first = false
	return area


func test_a_full_desk_is_dark_after_a_trip() -> void:
	var all: Array[String] = []
	all.assign(DESK)
	for room: Vector2 in ROOMS:
		var lit: Trace = _desk(all, room)
		var dark: Trace = _desk(all, room, true)
		check(dark.calls > 40, "the dark desk draws at %s" % room)
		for color: Color in [Tone.SPOT, OsScheme.standard().wall, OsScheme.standard().title]:
			check(lit.colors.has(color), "the lit desk has a light and a screen: %s" % color.to_html())
			check(not dark.colors.has(color), "no light and no screen is on after a trip: %s" % color.to_html())
		var brightest: float = 0.0
		for color: Color in dark.colors:
			brightest = maxf(brightest, color.get_luminance())
		var lit_brightest: float = 0.0
		for color: Color in lit.colors:
			lit_brightest = maxf(lit_brightest, color.get_luminance())
		check(brightest < lit_brightest * 0.75, "each thing is darker after a trip: %.2f and %.2f" % [brightest, lit_brightest])


func test_the_second_monitor_shows_the_colors_of_the_scheme() -> void:
	for scheme: OsScheme in OsScheme.all():
		var art: DeskArt = DeskArt.new()
		art.size = ROOMS[0]
		art.items = ["desk_monitor"]
		art.scheme = scheme
		var trace: Trace = Trace.new()
		art.paint(trace)
		art.free()
		check(trace.colors.has(scheme.wall) and trace.colors.has(scheme.title) and trace.colors.has(scheme.face),
				"the small window has the colors of %s" % scheme.id)


func test_the_desk_draws_again_only_after_a_change_of_its_things() -> void:
	var art: DeskArt = DeskArt.new()
	art.items = ["desk_plant", "prog_power"]
	var before: int = art.changes
	art.items = ["desk_plant", "prog_power", "joke_memory", "wall_brick"]
	equal(art.changes, before, "a new program does not change the desk")
	art.items = ["desk_plant", "prog_power", "desk_coffee"]
	equal(art.changes, before + 1, "a new thing on the desk changes it")
	art.free()


# ------------------------------------------------------------------- the desk in the garage

func _garage(items: Array[String], has_power: bool = true) -> Trace:
	var art: GarageArt = GarageArt.new()
	art.size = GaragePlan.BLOCK
	art.tone = GarageTone.lit(22)
	art.power = has_power
	art.items = items
	var trace: Trace = Trace.new()
	art.paint(trace)
	art.free()
	return trace


func test_each_item_shows_on_the_desk_in_the_garage() -> void:
	var plain: Trace = _garage([])
	var desk: Rect2 = GaragePlan.COMPUTER.grow(4.0)
	for id: String in DESK:
		var trace: Trace = _garage([id])
		var added: Rect2 = _added(plain, trace)
		check(added.size.x > 8.0 and added.size.y > 8.0, "%s shows in the garage: %s" % [id, added])
		if id != "desk_chair":
			check(desk.encloses(added), "%s is on the desk in the garage: %s" % [id, added])
	equal("\n".join(_garage(["prog_power", "wall_hill", "no such thing"]).log), "\n".join(plain.log),
			"a program and a look are not on the desk")
	var all: Array[String] = []
	all.assign(DESK)
	check(_garage(all).calls > plain.calls + 30, "a full desk draws in the garage")
	for hour: int in [3, 9, 14, 19]:
		for tone: GarageTone in [GarageTone.base(hour), GarageTone.lit(hour)]:
			var art: GarageArt = GarageArt.new()
			art.size = GaragePlan.BLOCK
			art.tone = tone
			art.items = all
			art.hour = hour
			var trace: Trace = Trace.new()
			art.paint(trace)
			art.free()
			check(trace.calls > 100, "a full desk draws at %d h" % hour)


func test_the_desk_in_the_garage_is_dark_after_a_trip() -> void:
	var all: Array[String] = []
	all.assign(DESK)
	var lit: Trace = _garage(all)
	var dark: Trace = _garage(all, false)
	var plain_dark: Trace = _garage([], false)
	var added: Dictionary[Color, bool] = {}
	for color: Color in dark.colors:
		if not plain_dark.colors.has(color):
			added[color] = true
	check(lit.colors.has(Shutters.WALL), "the screens show the system with power")
	check(not dark.colors.has(Shutters.WALL), "the screens are dark after a trip")
	equal(added.size(), 0, "the things on the desk add no color to the dark room: %s" % str(added.keys()))


func test_the_room_gives_the_items_of_the_player_to_the_desk() -> void:
	var state: GameState = GameState.create(Catalog.new(), 1)
	var room: GarageRoom = GarageRoom.new()
	room.size = Vector2(1280.0, 720.0)
	room.bind(state)
	equal(room.desk_items(), [] as Array[String], "a new game has an empty desk")
	state.items.append("desk_plant")
	state.items.append("prog_power")
	var before: int = room.desk_changes()
	room.refresh()
	equal(room.desk_items(), ["desk_plant"] as Array[String], "the room shows the plant")
	equal(room.desk_changes(), before + 1, "the room draws the desk again after a purchase")
	room.refresh()
	state.items.append("joke_memory")
	room.refresh()
	equal(room.desk_changes(), before + 1, "the room draws the desk again only after a change of the desk")
	state.items.append("desk_chair")
	room.refresh()
	equal(room.desk_items(), ["desk_plant", "desk_chair"] as Array[String], "and the chair")
	room.free()


func test_a_small_move_after_the_click_does_not_end_the_saver() -> void:
	var saver: OsSaver = OsSaver.new()
	saver.id = "saver_loss"
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.relative = Vector2.ONE
	saver.show_now()
	check(saver.take(move) and saver.is_on, "the hand moves after the click")
	saver.advance(1.0)
	check(saver.take(move) and not saver.is_on, "a later move ends it")
	saver.advance(OsSaver.WAIT)
	check(saver.is_on, "it starts itself after one minute")
	check(saver.take(move) and not saver.is_on, "then the first move ends it")
	saver.free()
