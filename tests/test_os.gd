extends TestCase
## Tests of the system of the work computer: the windows, the task bar, the color schemes,
## the message box, and the Begin menu. The programs here are only for the test.

const ROOM: Vector2 = Vector2(1000.0, 500.0)


class TestApp:
	extends OsApp
	var topic: String = "none"
	var refreshes: int = 0
	var pages: int = 0
	var count: int = 0
	var keys: int = 0
	var leaves: int = 0

	func open(new_topic: String) -> void:
		topic = new_topic

	func refresh() -> void:
		refreshes += 1

	func go_back() -> bool:
		pages -= 1
		return pages >= 0

	func badge() -> int:
		return count

	func leave_screen() -> void:
		leaves += 1

	func use_key(_event: InputEventKey) -> bool:
		keys += 1
		return true


func _app(id: String) -> TestApp:
	var app: TestApp = TestApp.new()
	app.app_id = id
	app.title = "Program %s" % id
	app.first_size = Vector2(400.0, 300.0)
	app.smallest = Vector2(200.0, 150.0)
	return app


func _desktop(ids: Array[String] = ["a", "b", "c"]) -> OsDesktop:
	var desktop: OsDesktop = OsDesktop.new()
	desktop.size = ROOM
	for id: String in ids:
		desktop.add_app(_app(id))
	return desktop


func _test_app(desktop: OsDesktop, id: String) -> TestApp:
	return desktop.apps[id] as TestApp


## True if the player can see and take enough of the title bar.
func _can_reach(desktop: OsDesktop, id: String) -> bool:
	var rect: Rect2 = desktop.window_rect(id)
	var bar: Rect2 = Rect2(rect.position, Vector2(rect.size.x, OsWindow.EDGE + OsWindow.BAR))
	var seen: Rect2 = bar.intersection(desktop.area())
	return seen.size.x >= 80.0 and seen.size.y >= OsWindow.BAR


# ---------------------------------------------------------------- the windows

func test_a_program_opens_in_front() -> void:
	var desktop: OsDesktop = _desktop()
	equal(desktop.front(), "", "no window is open")
	desktop.open_app("a")
	desktop.open_app("b", "page/2")
	equal(desktop.front(), "b", "the last one is in front")
	equal(desktop.open_ids(), ["a", "b"] as Array[String], "from the back to the front")
	equal(_test_app(desktop, "b").topic, "page/2", "the program gets the topic")
	check(_test_app(desktop, "b").refreshes > 0, "it shows the state")
	check(desktop.windows["a"].visible and desktop.windows["b"].visible, "both are on the screen")
	check(desktop.windows["b"].is_front and not desktop.windows["a"].is_front, "one has the color")
	check(desktop.windows["b"].get_index() > desktop.windows["a"].get_index(), "it covers the other")
	desktop.open_app("nothing")
	equal(desktop.front(), "b", "a program that does not exist changes nothing")
	desktop.free()


func test_an_icon_does_not_change_the_page_of_an_open_program() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a", "page/2")
	desktop.open_app("b")
	desktop.icons["a"].pressed.emit()
	equal(desktop.front(), "a", "it is in front")
	equal(_test_app(desktop, "a").topic, "page/2", "with the same page")
	desktop.close_app("a")
	desktop.icons["a"].pressed.emit()
	equal(_test_app(desktop, "a").topic, "", "a new start shows the first page")
	desktop.free()


func test_the_oldest_window_goes_to_the_task_bar() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	desktop.open_app("b")
	desktop.bring_to_front("a")
	desktop.open_app("c")
	check(not desktop.is_shown("b"), "the player used b before a")
	check(desktop.is_shown("a") and desktop.is_shown("c"), "two stay")
	check(desktop.tasks["b"].visible, "b is on the task bar")
	desktop.max_open = 3
	desktop.bring_to_front("b")
	check(desktop.is_shown("a") and desktop.is_shown("b") and desktop.is_shown("c"), "three fit now")
	desktop.max_open = 2
	check(not desktop.is_shown("a"), "a lower limit works at once")
	desktop.free()


func test_minimize_and_close() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	desktop.open_app("b")
	desktop.windows["b"].small_button.pressed.emit()
	equal(desktop.front(), "a", "the next one is in front")
	check(desktop.open_ids().has("b"), "b is still open")
	var before: int = _test_app(desktop, "b").refreshes
	desktop.refresh()
	equal(_test_app(desktop, "b").refreshes, before, "a window on the task bar does no work")
	desktop.tasks["b"].pressed.emit()
	equal(desktop.front(), "b", "its button brings it back")
	check(_test_app(desktop, "b").refreshes > before, "with the state of now")
	desktop.tasks["b"].pressed.emit()
	check(not desktop.is_shown("b"), "the button of the front window puts it away")
	desktop.windows["a"].close_button.pressed.emit()
	equal(desktop.open_ids(), ["b"] as Array[String], "a is closed")
	check(not desktop.tasks["a"].visible, "and has no button")
	equal(desktop.front(), "", "nothing is on the screen")
	desktop.free()


func test_a_program_knows_when_it_leaves_the_screen() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	desktop.open_app("b")
	var app: TestApp = _test_app(desktop, "a")
	equal(app.leaves, 0, "a window behind a different one is on the screen")
	desktop.open_app("c")
	equal(app.leaves, 1, "the limit puts it on the task bar")
	desktop.close_app("a")
	equal(app.leaves, 1, "it left before")
	desktop.close_app("b")
	equal(_test_app(desktop, "b").leaves, 1, "a closed window")
	desktop.leave_screen()
	equal(_test_app(desktop, "c").leaves, 1, "the player goes away")
	equal(app.leaves, 1, "a closed program does not leave again")
	check(desktop.is_shown("c"), "the window stays")
	desktop.free()


func test_a_program_that_is_not_there_has_no_icon_and_no_window() -> void:
	var desktop: OsDesktop = _desktop()
	var place: Vector2 = desktop.icons["b"].position
	desktop.open_app("b")
	desktop.set_installed("b", false)
	equal(desktop.front(), "", "its window closes")
	check(not desktop.icons["b"].visible, "no icon")
	check(not desktop.begin_menu.items.has("b"), "no line in the menu")
	equal(desktop.icons["c"].position, place, "the next icon takes the place")
	desktop.open_app("b")
	equal(desktop.front(), "", "it does not open")
	desktop.restore({"open": ["b", "c"]})
	equal(desktop.open_ids(), ["c"] as Array[String], "also not from a save")
	desktop.set_installed("b", true)
	check(desktop.icons["b"].visible and desktop.begin_menu.items.has("b"), "it is back")
	desktop.open_app("b")
	equal(desktop.front(), "b", "and it opens")
	desktop.free()


func test_a_window_moves_and_changes_its_size() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	desktop.open_app("b")
	var window: OsWindow = desktop.windows["a"]
	desktop.move_window("a", Vector2(100.0, 50.0))
	window.grabbed.emit("move", Vector2(300.0, 60.0))
	equal(desktop.front(), "a", "the window comes to the front")
	check(desktop.is_dragging() and desktop.is_busy(), "the player drags")
	window.pulled.emit(Vector2(340.0, 90.0))
	equal(desktop.window_rect("a"), Rect2(140.0, 80.0, 400.0, 300.0), "it follows the pointer")
	window.let_go.emit()
	check(not desktop.is_dragging(), "the player let it go")
	window.pulled.emit(Vector2(0.0, 0.0))
	equal(desktop.window_rect("a").position, Vector2(140.0, 80.0), "it stays there")
	window.grabbed.emit("size", Vector2(540.0, 380.0))
	window.pulled.emit(Vector2(590.0, 400.0))
	equal(desktop.window_rect("a"), Rect2(140.0, 80.0, 450.0, 320.0), "the corner follows")
	window.pulled.emit(Vector2(0.0, 0.0))
	equal(desktop.window_rect("a").size, Vector2(200.0, 150.0), "it has a smallest size")
	window.pulled.emit(Vector2(5000.0, 5000.0))
	check(desktop.area().encloses(desktop.window_rect("a")), "the corner stays on the screen")
	window.let_go.emit()
	desktop.free()


func test_a_window_fills_the_screen_and_goes_back() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	desktop.move_window("a", Vector2(120.0, 40.0))
	var before: Rect2 = desktop.window_rect("a")
	desktop.windows["a"].full_button.pressed.emit()
	equal(desktop.window_rect("a"), desktop.area(), "it fills the area above the task bar")
	desktop.windows["a"].grabbed.emit("move", Vector2.ZERO)
	check(not desktop.is_dragging(), "a full window does not move")
	desktop.windows["a"].full_button.pressed.emit()
	equal(desktop.window_rect("a"), before, "the old place")
	desktop.free()


func test_each_title_bar_stays_on_the_screen() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	for to: Vector2 in [Vector2(-9000.0, 0.0), Vector2(9000.0, 0.0), Vector2(0.0, -9000.0),
			Vector2(0.0, 9000.0), Vector2(9000.0, 9000.0), Vector2(-9000.0, -9000.0)]:
		desktop.move_window("a", to)
		check(_can_reach(desktop, "a"), "after a move to %s it is at %s" % [to, desktop.window_rect("a")])
	desktop.move_window("a", Vector2(880.0, 420.0))
	var before: Rect2 = desktop.window_rect("a")
	for small: Vector2 in [Vector2(700.0, 400.0), Vector2(300.0, 200.0), Vector2(150.0, 100.0)]:
		desktop.size = small
		desktop.arrange()
		check(_can_reach(desktop, "a"), "a screen of %s: %s" % [small, desktop.window_rect("a")])
	desktop.size = ROOM
	desktop.arrange()
	equal(desktop.window_rect("a"), before, "a large screen gives the old place back")
	desktop.free()


func test_a_window_that_nobody_moved_is_fully_on_the_screen() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.max_open = 3
	desktop.apps["b"].first_size = Vector2(980.0, 480.0)
	desktop.apps["c"].first_size = Vector2(3000.0, 2000.0)
	for id: String in ["a", "b", "c"]:
		desktop.open_app(id)
		check(desktop.area().encloses(desktop.window_rect(id)), "%s: %s" % [id, desktop.window_rect(id)])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(desktop.to_dict()))
	for shape: Vector2 in [Vector2(700.0, 400.0), Vector2(180.0, 140.0), ROOM]:
		desktop.size = shape
		desktop.arrange()
		for id: String in ["a", "b", "c"]:
			check(desktop.area().encloses(desktop.window_rect(id)), "%s in %s" % [id, shape])
	var small: OsDesktop = _desktop()
	small.max_open = 3
	small.size = Vector2(500.0, 330.0)
	small.restore(saved)
	for id: String in ["a", "b", "c"]:
		check(small.area().encloses(small.window_rect(id)), "%s after a load" % id)
	desktop.move_window("a", Vector2(900.0, 100.0))
	check(not desktop.area().encloses(desktop.window_rect("a")), "the player can move it partly out")
	desktop.free()
	small.free()


func test_a_window_opens_beside_its_neighbor() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.apps["b"].neighbor = "a"
	desktop.open_app("b")
	desktop.close_app("b")
	desktop.open_app("a")
	desktop.open_app("b")
	var first: Rect2 = desktop.window_rect("a")
	var second: Rect2 = desktop.window_rect("b")
	check(not first.intersects(second) and desktop.area().encloses(second), "%s, %s" % [first, second])
	desktop.close_app("b")
	desktop.move_window("a", Vector2(560.0, 20.0))
	desktop.open_app("b")
	check(desktop.window_rect("b").end.x <= 560.0, "the left side has the space")
	desktop.close_app("b")
	var wide: float = desktop.window_rect("a").size.x
	desktop.move_window("a", Vector2((desktop.area().size.x - wide) / 2.0 - 40.0, 20.0))
	desktop.open_app("b")
	equal(desktop.window_rect("b").end.x, desktop.area().end.x, "it hides less at the right edge")
	desktop.close_app("b")
	desktop.move_window("a", Vector2((desktop.area().size.x - wide) / 2.0 + 40.0, 20.0))
	desktop.open_app("b")
	equal(desktop.window_rect("b").position.x, 0.0, "it hides less at the left edge")
	desktop.free()


func test_the_task_bar_keeps_its_order() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.max_open = 3
	for id: String in ["c", "a", "b"]:
		desktop.open_app(id)
	desktop.bring_to_front("c")
	check(desktop.tasks["c"].position.x < desktop.tasks["a"].position.x
			and desktop.tasks["a"].position.x < desktop.tasks["b"].position.x, "the order of the start")
	desktop.add_tray("power", "Power")
	var last: Rect2 = desktop.tasks["b"].get_rect()
	check(last.end.x <= desktop.tray_rect().position.x, "the buttons do not cover the clock")
	var many: Array[String] = []
	for number: int in 12:
		many.append("p%d" % number)
	var full: OsDesktop = _desktop(many)
	for id: String in many:
		full.open_app(id)
	check(full.tasks["p11"].get_rect().end.x <= full.tray_rect().position.x, "12 programs fit")
	desktop.free()
	full.free()


func test_esc_closes_a_page_and_then_the_window() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	desktop.open_app("b")
	_test_app(desktop, "b").pages = 1
	check(desktop.go_back(), "the page")
	equal(desktop.front(), "b", "the window is still open")
	check(desktop.go_back() and desktop.go_back(), "both windows")
	equal(desktop.front(), "", "all are closed")
	check(not desktop.go_back(), "there is nothing to close")
	desktop.free()


func test_the_windows_come_back_from_a_save() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.max_open = 3
	for id: String in ["c", "a", "b"]:
		desktop.open_app(id)
	desktop.bring_to_front("a")
	desktop.minimize_app("b")
	desktop.move_window("a", Vector2(300.0, 120.0))
	desktop.toggle_full("c")
	desktop.bring_to_front("a")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(desktop.to_dict()))
	var next: OsDesktop = _desktop()
	next.max_open = 3
	next.restore(saved)
	equal(next.open_ids(), desktop.open_ids(), "the order")
	equal(next.front(), "a", "the front window")
	check(not next.is_shown("b") and next.is_full("c"), "small and full")
	equal(next.window_rect("a"), desktop.window_rect("a"), "the place")
	check(next.tasks["c"].position.x < next.tasks["a"].position.x, "the order of the task bar")
	check(_test_app(next, "a").refreshes > 0, "the program shows the state")
	next.free()
	# A smaller screen, and only two windows.
	var small: OsDesktop = OsDesktop.new()
	small.size = Vector2(360.0, 240.0)
	for id: String in ["a", "b", "c"]:
		small.add_app(_app(id))
	small.restore(saved)
	check(_can_reach(small, "a") and _can_reach(small, "c"), "the player can use them")
	small.free()
	desktop.free()


func test_a_damaged_save_opens_no_wrong_window() -> void:
	for saved: Dictionary in [
		{}, {"open": 4, "places": "x"}, {"open": ["gone", 7, "a", "a"], "small": ["b", "gone"]},
		{"open": ["a"], "places": {"a": [1, 2, "x", 4], "gone": [1, 2, 3, 4]}},
		{"open": ["a"], "places": {"a": [-1e30, 1e30, 1e30, -5]}},
	]:
		var desktop: OsDesktop = _desktop()
		desktop.restore(saved)
		for id: String in desktop.open_ids():
			equal(id, "a", "only a known program")
			check(_can_reach(desktop, id), "%s: %s" % [saved, desktop.window_rect(id)])
		desktop.free()


# ---------------------------------------------------------------- the shapes

## Counts the real pixels that a line of a bevel covers. The screen fills a pixel if its
## center is in the box.
func _pixels(from: float, to: float, zoom: float) -> int:
	return ceili(to * zoom - 0.5 - 0.0001) - ceili(from * zoom - 0.5 - 0.0001)


func test_each_line_of_a_bevel_is_one_real_pixel() -> void:
	var old: float = Shutters.pixel
	for zoom: float in [1.0, 1.5, 2.0, 0.75, 1.3671875, 3.0]:
		Shutters.pixel = 1.0 / zoom
		for x: float in [0.0, 7.0, 34.0, 111.0]:
			var layers: Array[Shutters.Layer] = Shutters.layers(Shutters.Shape.RAISED,
					Rect2(x, x, 90.0, 24.0), OsScheme.standard(), Color.WHITE)
			var out: Rect2 = layers[0].rect
			var light: Rect2 = layers[1].rect
			var face: Rect2 = layers[3].rect
			equal(_pixels(light.end.x, out.end.x, zoom), 1, "the dark line at %.2f, %d" % [zoom, x])
			equal(_pixels(face.end.x, light.end.x, zoom), 1, "the shadow at %.2f, %d" % [zoom, x])
			equal(_pixels(out.position.x, face.position.x, zoom), 1, "the light at %.2f, %d" % [zoom, x])
	Shutters.pixel = old


func test_the_number_on_an_icon_and_the_title_change() -> void:
	var desktop: OsDesktop = _desktop()
	var app: TestApp = _test_app(desktop, "a")
	app.title = "New title"
	app.changed.emit()
	equal(desktop.windows["a"].title, "New title", "the window")
	equal(desktop.tasks["a"].tooltip_text, "New title", "the task bar")
	equal(desktop.badges.get("a", 0), 0, "no number")
	app.count = 3
	app.changed.emit()
	equal(desktop.badges["a"], 3, "the program says that the number changed")
	app.count = 4
	desktop.refresh()
	equal(desktop.badges["a"], 4, "the number changes also while the window is closed")
	desktop.free()


func test_the_title_bar_has_the_icon_of_the_program() -> void:
	var desktop: OsDesktop = _desktop()
	equal(desktop.windows["a"].icon, "a", "the id of the program")
	_test_app(desktop, "b").icon = "shop"
	_test_app(desktop, "b").changed.emit()
	equal(desktop.windows["b"].icon, "shop", "a picture with a different name")
	equal(desktop.box.window.icon, "", "a message box has the shutter")
	desktop.free()


## Each name of a program that the player can buy, and the longest ones of the system.
const NAMES: Array[String] = [
	"Shop", "Inventory", "Power Manager", "Newsletter Wizard", "Sell-O-Matic", "Registry Polish",
	"Helpful Toolbar", "Download More Memory 2.0", "Display settings",
]


func test_the_full_name_of_an_icon_shows() -> void:
	for name: String in NAMES:
		var lines: PackedStringArray = OsDesktop.name_lines(name)
		check(lines.size() in [1, 2], "%s has one or two lines" % name)
		equal(" ".join(lines), name, "no letter is lost")
		for line: String in lines:
			check(OsDesktop.name_width(line) <= OsDesktop.ICON.x, "'%s' fits" % line)
	var long: PackedStringArray = OsDesktop.name_lines("A very long name of a program that nobody can read")
	equal(long.size(), 2, "never more than two lines")
	check(long[1].ends_with("..."), "the dots say that there is more")


func test_the_icons_fit_on_the_smallest_screen() -> void:
	var ids: Array[String] = []
	for number: int in 14:
		ids.append("p%d" % number)
	var desktop: OsDesktop = _desktop(ids)
	# The desktop has this size in a window of 1280 x 720.
	desktop.size = Vector2(1212.0, 543.0)
	desktop.arrange()
	var before: Array[Rect2] = []
	for id: String in ids:
		var rect: Rect2 = desktop.icons[id].get_rect()
		check(desktop.area().encloses(rect), "%s is on the screen: %s" % [id, rect])
		for other: Rect2 in before:
			check(not other.intersects(rect), "%s covers no other icon" % id)
		before.append(rect)
	desktop.free()


func test_the_menu_has_the_colors_of_the_scheme() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.set_scheme(OsScheme.find("scheme_teal"))
	equal(desktop.begin_menu.shut_down.scheme.id, "scheme_teal", "the pictures of the menu")
	desktop.free()


func test_the_saver_covers_the_desktop() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.arrange()
	equal(desktop.saver.get_rect(), Rect2(Vector2.ZERO, ROOM), "all of it")
	desktop.set_scheme(OsScheme.find("scheme_teal"))
	equal(desktop.saver.scheme.id, "scheme_teal", "the colors")
	desktop.free()


# ---------------------------------------------------------------- the schemes and the theme

func test_the_schemes_have_their_ids() -> void:
	var ids: Array[String] = []
	for scheme: OsScheme in OsScheme.all():
		ids.append(scheme.id)
	equal(ids, ["scheme_slat", "scheme_condiment", "scheme_teal", "scheme_contrast"] as Array[String],
			"the four schemes")
	equal(OsScheme.standard().id, "scheme_slat", "the first one is free")
	equal(OsScheme.find("scheme_teal").name, "Teal Deal", "by its id")
	equal(OsScheme.find("gone").id, "scheme_slat", "an unknown id gives the standard one")


func _readable(scheme: OsScheme, text: Color, ground: Color, what: String) -> void:
	var ratio: float = Tone.contrast(text, ground)
	check(ratio >= 4.5, "%s, %s: %.2f" % [scheme.name, what, ratio])


func test_each_text_is_easy_to_read_in_each_scheme() -> void:
	for scheme: OsScheme in OsScheme.all():
		for ground: Color in [scheme.face, scheme.face_high, scheme.field]:
			_readable(scheme, scheme.text, ground, "text")
			_readable(scheme, scheme.quiet(), ground, "quiet text")
			_readable(scheme, scheme.bad, ground, "a warning")
		_readable(scheme, scheme.title_text, scheme.title, "the front title")
		_readable(scheme, scheme.title_text, scheme.title_off, "a quiet title")
		_readable(scheme, scheme.select_text, scheme.select, "the selection")
		_readable(scheme, scheme.wall_text, scheme.wall, "the name of an icon")
		_readable(scheme, scheme.wall_text, scheme.wall.darkened(0.12), "a name on a slat")


## [type of the control, its text color, its surface]. An empty surface is the window itself.
const PAIRS: Array[Array] = [
	["Button", "font_color", "normal"], ["Button", "font_hover_color", "hover"],
	["Button", "font_pressed_color", "pressed"], ["Button", "font_disabled_color", "disabled"],
	["PrimaryButton", "font_color", "normal"], ["DangerButton", "font_color", "normal"],
	["FlatButton", "font_hover_color", "hover"], ["MenuItem", "font_color", "normal"],
	["MenuItem", "font_hover_color", "hover"], ["OptionButton", "font_color", "normal"],
	["CheckBox", "font_color", "normal"], ["CheckBox", "font_disabled_color", "disabled"],
	["LineEdit", "font_color", "normal"], ["LineEdit", "font_placeholder_color", "normal"],
	["LineEdit", "font_uneditable_color", "read_only"], ["PopupMenu", "font_color", "panel"],
	["PopupMenu", "font_hover_color", "hover"], ["PopupMenu", "font_disabled_color", "panel"],
	["TabBar", "font_selected_color", "tab_selected"], ["TabBar", "font_hovered_color", "tab_hovered"],
	["TabBar", "font_unselected_color", "tab_unselected"], ["ProgressBar", "font_color", "background"],
	["Tree", "font_color", "panel"], ["Tree", "font_selected_color", "selected"],
	["Tree", "font_hovered_color", "hovered"], ["Tree", "title_button_color", "title_button_normal"],
	["Tree", "title_button_color", "title_button_hover"], ["ItemList", "font_color", "panel"],
	["ItemList", "font_selected_color", "selected"],
	["Label", "font_color", ""], ["DimLabel", "font_color", ""], ["SmallLabel", "font_color", ""],
	["NumberLabel", "font_color", ""], ["BadLabel", "font_color", ""],
	["RichTextLabel", "default_color", ""], ["LinkButton", "font_color", ""],
]


func test_each_control_is_easy_to_read_in_each_scheme() -> void:
	for scheme: OsScheme in OsScheme.all():
		var theme: Theme = OsTheme.build(scheme)
		for pair: Array in PAIRS:
			var what: String = "%s %s" % [pair[0], pair[1]]
			check(theme.has_color(pair[1], pair[0]), "%s has a color" % what)
			var ground: Color = scheme.face
			if not (pair[2] as String).is_empty():
				check(theme.has_stylebox(pair[2], pair[0]), "%s has a surface" % what)
				ground = (theme.get_stylebox(pair[2], pair[0]) as OsBevel).face
			_readable(scheme, theme.get_color(pair[1], pair[0]), ground, what)
		_readable(scheme, theme.get_color("font_color", "TooltipLabel"),
				(theme.get_stylebox("panel", "TooltipPanel") as OsBevel).face, "a tooltip")
		for type: String in ["HSlider", "VScrollBar", "HScrollBar"]:
			check(theme.get_stylebox_list(type).size() > 0 and theme.get_icon_list(type).size() > 0,
					"%s has the old look" % type)
		check(theme.has_stylebox("panel", "ScrollContainer")
				and theme.has_stylebox("panel", "PanelContainer"), "the panels too")


func test_red_stays_red_in_each_scheme() -> void:
	for scheme: OsScheme in OsScheme.all():
		check(scheme.bad.h < 0.05 or scheme.bad.h > 0.95, "%s: a red hue" % scheme.name)
		check(scheme.bad.s > 0.6, "%s: a strong red" % scheme.name)
		# The sign has a light line around it, so it does not go away on a red title.
		for ground: Color in [scheme.title, scheme.title_off, scheme.wall]:
			check(Tone.contrast(Tone.PAPER, ground) >= 3.0, "%s: the sign on %s" % [scheme.name, ground])
	check(Tone.contrast(Tone.PAPER, Tone.NIGHT_0) >= 3.0
			and Tone.contrast(Tone.RED, Tone.NIGHT_0) >= 3.0, "the lines of the sign")


func test_a_scheme_changes_all_windows() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	var before: Rect2 = desktop.window_rect("a")
	desktop.set_scheme(OsScheme.find("scheme_condiment"))
	equal(desktop.windows["b"].scheme.id, "scheme_condiment", "also a closed window")
	equal(desktop.box.window.scheme.id, "scheme_condiment", "the message box")
	equal(desktop.theme, OsTheme.build(OsScheme.find("scheme_condiment")), "the controls")
	equal(desktop.window_rect("a"), before, "no place changes")
	desktop.free()


# ---------------------------------------------------------------- the box and the menu

func test_a_message_box_gives_the_answer() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_app("a")
	var answers: Array[int] = []
	var note: Callable = func(index: int) -> void: answers.append(index)
	desktop.apps["a"].ask("Sale", "Sell this part?", ["Sell it", "Keep it"], note)
	check(desktop.is_asking() and desktop.is_busy(), "the player must answer")
	equal(desktop.box.window.title, "Sale", "the title")
	equal(desktop.box.text(), "Sell this part?", "the text")
	desktop.box.buttons[1].pressed.emit()
	equal(answers, [1] as Array[int], "the second button")
	check(not desktop.is_asking(), "the box is closed")
	desktop.ask("One", "First.", [], note)
	desktop.ask("Two", "Second.", ["OK"], note)
	equal(desktop.box.text(), "First.", "the second question waits")
	check(desktop.go_back(), "Esc closes the box")
	equal(answers, [1, -1] as Array[int], "with no answer")
	equal(desktop.box.text(), "Second.", "now the second one")
	equal(desktop.front(), "a", "the window is still open")
	desktop.box.buttons[0].pressed.emit()
	equal(answers, [1, -1, 0] as Array[int], "the last answer")
	desktop.free()


func test_a_question_after_an_answer_shows() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.ask("One", "First.", ["OK"], func(_index: int) -> void:
		desktop.ask("Two", "Next.", ["OK"]))
	desktop.box.buttons[0].pressed.emit()
	equal(desktop.box.text(), "Next.", "the answer opens a new box")
	desktop.drop_questions()
	check(not desktop.is_asking() and not desktop.box.visible, "a new game has no old question")
	desktop.free()


func test_the_begin_menu_opens_programs() -> void:
	var desktop: OsDesktop = _desktop(["a", "b", OsDesktop.SETTINGS])
	var counts: Array[int] = [0]
	desktop.shut_down_pressed.connect(func() -> void: counts[0] += 1)
	desktop.begin_button.pressed.emit()
	check(desktop.begin_menu.visible, "the menu is open")
	equal(desktop.begin_menu.items.keys(), ["a", "b", OsDesktop.SETTINGS],
			"all programs, then the display")
	check(not desktop.icons.has(OsDesktop.SETTINGS), "the settings have no icon")
	desktop.begin_menu.items["b"].pressed.emit()
	equal(desktop.front(), "b", "the program opens")
	check(not desktop.begin_menu.visible, "the menu closes")
	desktop.open_begin()
	check(desktop.go_back(), "Esc closes the menu first")
	equal(desktop.front(), "b", "and not the window")
	desktop.open_begin()
	desktop.begin_menu.shut_down.pressed.emit()
	equal(counts[0], 1, "Shut down...")
	desktop.free()


# ---------------------------------------------------------------- the list and the keys

func test_the_begin_menu_shows_a_different_tip_each_time() -> void:
	var desktop: OsDesktop = _desktop()
	desktop.open_begin()
	check(not desktop.begin_menu.tip_label.visible, "with no tip, there is no empty line")
	desktop.close_begin()
	desktop.begin_menu.tips = ["one", "two", "three"] as Array[String]
	var seen: Dictionary[String, bool] = {}
	for time: int in 3:
		desktop.open_begin()
		seen[desktop.begin_menu.tip_label.text] = true
		desktop.close_begin()
	equal(seen.size(), 3, "three times, three tips")
	check(desktop.begin_menu.tip_label.visible, "the line shows")
	desktop.free()


func _list(count: int) -> OsList:
	var list: OsList = OsList.new()
	list.columns = [OsList.Column.make("Name", 100.0, 1.0), OsList.Column.make("Price", 80.0, 0.0, true)]
	list.size = Vector2(300.0, OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * 10.0)
	var rows: Array[OsList.Row] = []
	for number: int in count:
		rows.append(OsList.Row.make("r%d" % number, PackedStringArray(["Row", str(number)])))
	list.show_rows(rows)
	return list


func test_a_list_finds_the_row_and_the_head_below_the_pointer() -> void:
	var list: OsList = _list(200)
	equal(list.visible_count(), 10, "ten rows fit")
	equal(list.head_at(Vector2(10.0, 10.0)), 0, "the first head")
	equal(list.head_at(Vector2(260.0, 10.0)), 1, "the last head")
	equal(list.row_at(Vector2(10.0, 10.0)), -1, "a head is no row")
	equal(list.row_at(Vector2(10.0, OsList.HEAD + 5.0)), 0, "the first row")
	list.select("r150")
	check(150 >= list.first_index() and 150 < list.first_index() + 10, "the selected row shows")
	equal(list.row_at(Vector2(10.0, OsList.HEAD + 5.0)), list.first_index(), "the list moved")
	list.show_rows([])
	equal(list.selected, "", "a row that is gone is not selected")
	equal(list.row_at(Vector2(10.0, OsList.HEAD + 5.0)), -1, "an empty list has no row")
	list.free()


func test_a_long_text_in_a_list_ends_with_dots() -> void:
	var list: OsList = _list(2)
	list.rows[0].cells[0] = "The Very Long Name of a Small Model That Knows Nothing"
	var text: String = list.cell_text(0, 0)
	check(text.ends_with("...") and text.begins_with("The Very"), text)
	equal(list.cell_text(1, 0), "Row", "a short text stays")
	equal(list.cell_text(1, 1), "1", "a number stays")
	list.free()


func test_a_list_tells_what_the_player_does() -> void:
	var list: OsList = _list(30)
	var told: Array[String] = []
	list.picked.connect(func(id: String) -> void: told.append(id))
	list.activated.connect(func(id: String) -> void: told.append("use " + id))
	list.head_pressed.connect(func(column: int) -> void: told.append("head %d" % column))
	var push: InputEventMouseButton = InputEventMouseButton.new()
	push.button_index = MOUSE_BUTTON_LEFT
	push.pressed = true
	push.position = Vector2(10.0, OsList.HEAD + OsList.LINE * 2.0 + 5.0)
	list._gui_input(push)
	push.double_click = true
	list._gui_input(push)
	push.position = Vector2(10.0, 8.0)
	list._gui_input(push)
	list.move(1)
	equal(told, ["r2", "use r2", "head 0", "r3"] as Array[String], "the signals")
	list.free()


func test_a_key_goes_to_the_front_program_only() -> void:
	var desktop: OsDesktop = _desktop()
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_F
	event.pressed = true
	check(not desktop.use_key(event), "no window is open")
	desktop.open_app("a")
	desktop.open_app("b")
	check(desktop.use_key(event), "b uses it")
	equal(_test_app(desktop, "b").keys, 1, "one time")
	equal(_test_app(desktop, "a").keys, 0, "a is behind")
	desktop.ask("One", "First.", ["OK"])
	check(not desktop.use_key(event), "a question comes first")
	desktop.free()
