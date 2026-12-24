extends TestCase
## The rule of `DrawnFrame`, and the owners of a viewport that need no tree. The test counts the
## drawn frames itself, because a test with no screen draws nothing.

static var _drawn: int = 0


func _count_here() -> void:
	_drawn = 10
	DrawnFrame.counter = func() -> int: return _drawn


func test_a_wish_waits_until_the_engine_draws() -> void:
	_count_here()
	var frame: DrawnFrame = DrawnFrame.new()
	check(frame.is_drawn(), "nobody asked, so nothing waits")
	frame.ask()
	for turn: int in 400:
		check(not frame.is_drawn(), "a turn with no drawing is not a frame")
	_drawn += 1
	check(frame.is_drawn() and not frame.is_drawn(2), "one frame, and not two")
	_drawn += 1
	check(frame.is_drawn(2), "two frames")
	frame.ask()
	check(not frame.is_drawn(), "the next wish waits again")
	DrawnFrame.counter = Callable()


func test_with_no_screen_nothing_waits() -> void:
	var frame: DrawnFrame = DrawnFrame.new()
	frame.ask()
	check(frame.is_drawn() and frame.is_drawn(5), "a test goes on at once")


func test_a_viewport_that_rests_has_no_wish() -> void:
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(640, 360)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	DrawnFrame.rest(view)
	equal([view.size, view.render_target_update_mode], [DrawnFrame.IDLE_SIZE, SubViewport.UPDATE_DISABLED], "small, and it does not draw")
	view.free()
