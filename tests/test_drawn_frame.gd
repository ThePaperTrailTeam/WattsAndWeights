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


func test_a_picture_of_a_part_waits_for_its_frame() -> void:
	_count_here()
	PartPictures.clear()
	var worker: PartPictures = PartPictures.new()
	worker._ready()
	PartPictures.picture(TestParts.make("gpu", {}), Vector2i(64, 48))
	for turn: int in 50:
		worker._process(0.01)
	# The view has four times the size of a small picture.
	equal([worker._job.size(), worker._view.size], [3, Vector2i(256, 192)], "nothing drew, so nobody reads the picture")
	_drawn += 1
	worker._process(0.01)
	equal(worker._job.size(), 3, "one frame more, for the graphics card")
	PartPictures.clear()
	worker.free()
	DrawnFrame.counter = Callable()


func test_the_first_screen_waits_for_a_window_that_nobody_sees() -> void:
	_count_here()
	var screen: LoadingScreen = LoadingScreen.new()
	screen.open()
	for turn: int in 100:
		screen.advance(1.0, false)
	check(screen.is_waiting(), "the room had no time for its pictures")
	for turn: int in 30:
		_drawn += 1
		screen.advance(1.0, false)
	check(not screen.is_waiting(), "a very slow computer starts too")
	screen.free()
	DrawnFrame.counter = Callable()


## The picture covers the live door, so the two must have the same size and place.
func test_the_picture_of_the_door_fits_the_live_door() -> void:
	equal(Vector2i(LoadingScreen.PICTURE.get_size()), LoadingScreen.PICTURE_SIZE, "the size of the file")
	var lamp: Vector3 = WorldDoor.opening_corners(1.0)[0]
	var whole: Vector2 = Vector2(LoadingScreen.PICTURE_SIZE)
	var world: GarageWorld = GarageWorld.new()
	var eye: Transform3D = world.view_eye("door")
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(960.0, 720.0),
			Vector2(1720.0, 720.0), Vector2(2560.0, 720.0)]:
		var rect: Rect2 = LoadingScreen.picture_rect(window)
		check(rect.position.x <= 0.0 and rect.end.x >= window.x, "it fills the window %s" % window)
		var flat: Vector2 = rect.position + GarageLayout.project_from(eye, WorldDoor.FOV, lamp, whole) * rect.size / whole
		var live: Vector2 = GarageLayout.project_from(eye, WorldDoor.FOV, lamp, window)
		near(rect.size.x / rect.size.y, whole.x / whole.y, 0.0001, "with no stretch")
		near(flat.distance_to(live), 0.0, 0.01, "a corner of the door is at one place at %s" % window)
	world.free()
