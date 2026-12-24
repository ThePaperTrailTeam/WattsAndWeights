extends TestCase
## Tests of the worn look of the paper style: the picture of a sheet, its edge, the style
## boxes, and the light of the room.


func test_the_picture_of_a_sheet_keeps_the_contrast_of_each_text() -> void:
	var picture: Image = PaperArt.sheet_picture().get_image()
	equal(picture.get_width(), PaperArt.SIDE, "the picture has its side")
	var level: float = PaperArt.sheet_level()
	var values: Array[float] = []
	var tones: Dictionary[int, bool] = {}
	for y: int in range(0, picture.get_height(), 3):
		for x: int in range(0, picture.get_width(), 3):
			var value: float = picture.get_pixel(x, y).get_luminance()
			values.append(value)
			tones[int(value * 255.0)] = true
	values.sort()
	check(tones.size() >= 10, "the picture has fibers and creases, and not one flat color: %d tones" % tones.size())
	# The paper as a whole keeps the color of the sheet: the color that draws the picture
	# takes the mean of the picture away.
	var tone: Color = PaperArt.sheet_tone(PaperTheme.SHEET)
	near(tone.g * level, PaperTheme.SHEET.g, 0.004, "the mean of the drawn paper is the color of the sheet")
	check(level > 0.9 and level <= 1.0, "the picture is near to white: %.3f" % level)
	# The marks are weak: 98 of 100 points are 5 percent or less from the mean.
	check(values[values.size() / 50] >= level * 0.95 and values[values.size() - 1] <= level * 1.08,
			"the marks of the paper are weak: from %.3f to %.3f around %.3f" % [values[values.size() / 50], values[values.size() - 1], level])
	# Each color of text, in each light of the room, on the mean paper.
	for light: Color in [Color.WHITE, PaperTheme.LAMP_LIGHT, PaperTheme.DARK_ROOM]:
		for ink: Color in [PaperTheme.INK, PaperTheme.FAINT, PaperTheme.BAD, PaperTheme.FOCUS]:
			var paper: Color = Color(tone.r * level, tone.g * level, tone.b * level) * light
			var ratio: float = Tone.contrast(ink * light, paper)
			check(ratio >= 4.5, "the text %s has a contrast of %.1f on the paper in the light %s" % [ink.to_html(false), ratio, light.to_html(false)])
	equal(PaperArt.sheet_picture(), PaperArt.sheet_picture(), "the picture is made one time")


func test_the_edge_of_a_sheet_is_not_straight_and_stays_in_its_area() -> void:
	for size: Vector2 in [Vector2(356.0, 300.0), Vector2(380.0, 640.0), Vector2(120.0, 60.0)]:
		var rect: Rect2 = Rect2(Vector2(40.0, 20.0), size)
		var points: PackedVector2Array = PaperArt.edge_points(rect)
		check(points.size() >= 12, "the edge has many points: %d" % points.size())
		var moved: int = 0
		for point: Vector2 in points:
			check(rect.grow(0.01).has_point(point), "the point %s is in the area of the sheet %s" % [point, rect])
			var far: float = minf(minf(point.x - rect.position.x, rect.end.x - point.x), minf(point.y - rect.position.y, rect.end.y - point.y))
			check(far <= 3.2, "the edge is 3 pixels or less from the straight edge, so no text is cut: %.2f" % far)
			moved += 1 if far > 0.2 else 0
		check(moved >= points.size() / 2, "the edge is not exactly straight: %d of %d points" % [moved, points.size()])
		check(Geometry2D.triangulate_polygon(points).size() >= 3, "the engine can fill the shape of the sheet")


func test_the_style_boxes_of_the_paper_are_worn_paper_and_pen() -> void:
	var sheet: StyleBox = PaperTheme.sheet(18.0)
	check(sheet is PaperBox and (sheet as PaperBox).kind == PaperBox.Kind.SHEET, "the sheet is a box of the worn paper")
	equal(sheet.get_content_margin(SIDE_LEFT), 18.0, "the sheet keeps its margin")
	equal(sheet.get_content_margin(SIDE_TOP), 18.0, "at each side")
	var theme: Theme = PaperTheme.build()
	equal((theme.get_stylebox("normal", "Button") as PaperBox).kind, PaperBox.Kind.PEN, "a button is a box that a pen drew")
	equal((theme.get_stylebox("normal", "PrimaryButton") as PaperBox).kind, PaperBox.Kind.MARKER, "the usual choice has the stroke of a marker")
	equal((theme.get_stylebox("hover", "Button") as PaperBox).kind, PaperBox.Kind.MARKER, "the button below the pointer has a pale stroke")
	equal((theme.get_stylebox("disabled", "Button") as PaperBox).kind, PaperBox.Kind.PRINT, "a button that does not work is a thin printed box")
	var focus: StyleBoxFlat = theme.get_stylebox("focus", "Button") as StyleBoxFlat
	check(focus != null and focus.border_color == PaperTheme.FOCUS and focus.border_width_top == 3, "the frame of the keyboard stays 3 pixels wide in its color")
	check(Tone.contrast(PaperTheme.FOCUS, PaperTheme.SHEET) >= 4.5 and Tone.contrast(PaperTheme.FOCUS, PaperTheme.MARKER) >= 3.0, "and it shows on the paper and on the marker")
	check(Tone.contrast(PaperTheme.INK, PaperTheme.MARKER.darkened(0.12)) >= 4.5, "the text is easy to read on the darkest marker")
	# Each kind draws on a canvas item with no error, also if the area is empty.
	var panel: Control = Control.new()
	for kind: PaperBox.Kind in [PaperBox.Kind.SHEET, PaperBox.Kind.PEN, PaperBox.Kind.MARKER, PaperBox.Kind.PRINT]:
		var box: PaperBox = PaperBox.make(kind, PaperTheme.SHEET, PaperTheme.INK, 6.0, 10.0)
		equal(box.get_content_margin(SIDE_LEFT), 10.0, "the box has its side margin")
		equal(box.get_content_margin(SIDE_BOTTOM), 6.0, "and its other margin")
		box.draw(panel.get_canvas_item(), Rect2(0.0, 0.0, 200.0, 40.0))
		box.draw(panel.get_canvas_item(), Rect2())
	PaperArt.tape(panel.get_canvas_item(), Vector2(30.0, 0.0), Vector2(62.0, 22.0), -4.0)
	panel.free()


func test_the_text_of_a_paper_sheet_is_below_its_tape() -> void:
	for turn: float in [PaperSheet.TAPE_TURNS.x, PaperSheet.TAPE_TURNS.y]:
		var lean: float = deg_to_rad(absf(turn))
		var low: float = PaperSheet.TAPE.x / 2.0 * sin(lean) + PaperSheet.TAPE.y / 2.0 * cos(lean)
		check(PaperSheet.MARGIN > low + 2.0, "the margin is larger than the part of the tape on the paper: %.1f" % low)


func test_the_light_of_the_room_is_on_each_paper() -> void:
	equal(PaperTheme.room_light(13.0, true), Color.WHITE, "by day the paper has white light")
	equal(PaperTheme.room_light(23.0, true), PaperTheme.LAMP_LIGHT, "at night it has the warm light of the lamps")
	equal(PaperTheme.room_light(3.0, true), PaperTheme.LAMP_LIGHT, "also after midnight")
	equal(PaperTheme.room_light(13.0, false), PaperTheme.DARK_ROOM, "with no power it is in a dark room, also by day")
	var dawn: Color = PaperTheme.room_light(7.0, true)
	check(dawn.b > PaperTheme.LAMP_LIGHT.b and dawn.b < 1.0, "in the morning the light changes in a soft way: %s" % dawn)
