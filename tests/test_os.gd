extends TestCase
## Tests of the system of the work computer: the windows and the task bar. The programs here are only for the test.

const ROOM: Vector2 = Vector2(1000.0, 500.0)


class TestApp:
	extends OsApp
	var topic: String = "none"
	var refreshes: int = 0
	var pages: int = 0
	var count: int = 0

	func open(new_topic: String) -> void:
		topic = new_topic

	func refresh() -> void:
		refreshes += 1

	func go_back() -> bool:
		pages -= 1
		return pages >= 0

	func badge() -> int:
		return count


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
	desktop.free()
