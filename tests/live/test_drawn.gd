extends LiveCase
## The pictures of the room while the engine draws nothing, as in the change to the full screen.
## The test counts the drawn frames itself, and it calls the steps itself.

static var _drawn: int = 0


func _view() -> StillView:
	_drawn = 10
	DrawnFrame.counter = func() -> int: return _drawn
	var view: StillView = StillView.new()
	view.size = Vector2(640.0, 360.0)
	view.set_world(GarageWorld.new())
	view.set_mix({"day": Color.WHITE}, 1.0, true)
	tree.root.add_child(view)
	view.refresh()
	return view


func _close_view(view: StillView) -> void:
	DrawnFrame.counter = Callable()
	view.queue_free()
	await frames(1)


## Draws frames until the queue is empty.
func _draw_all(view: StillView) -> void:
	for turn: int in 500:
		if not view.is_busy():
			return
		view._draw_next()
		_drawn += 1
	check(false, "the pictures never end")


func test_no_picture_goes_on_while_nothing_draws() -> void:
	var view: StillView = _view()
	while view.layers_drawn == 0:
		view._draw_next()
		_drawn += 1
	var left: int = view._queue.size()
	view._draw_next()
	for turn: int in 400:
		view._draw_next()
	equal([view.layers_drawn, view._queue.size()], [2, left - 1], "one layer for one drawn frame")
	_drawn += 1
	await _close_view(view)


func test_the_room_gets_small_only_after_its_last_frame() -> void:
	var view: StillView = _view()
	while view.is_busy():
		view._draw_next()
		if view.is_busy():
			_drawn += 1
	var full: Vector2i = view.picture_size()
	for turn: int in 400:
		view._draw_next()
	equal([view._view.size, view._view.render_target_update_mode], [full, SubViewport.UPDATE_ONCE], "the last layer still waits")
	_drawn += 1
	view._draw_next()
	equal([view._view.size, view._view.render_target_update_mode], [DrawnFrame.IDLE_SIZE, SubViewport.UPDATE_DISABLED], "and then the memory goes back")
	await _close_view(view)


func test_a_layer_that_did_not_draw_waits_for_the_end_of_a_move() -> void:
	var view: StillView = _view()
	_draw_all(view)
	view.want_view("rack")
	while not view._pending.begins_with("rack/"):
		_drawn += 1
		view._draw_next()
	var layer: String = view._pending
	view.set_live(true)
	equal([view._queue[0], view._stores[layer].render_target_update_mode], [layer, SubViewport.UPDATE_DISABLED], "the lights are different now, so the layer goes back")
	view.set_live(false)
	_drawn += 1
	_draw_all(view)
	check(view.has_view("rack"), "all layers are there")
	await _close_view(view)


func test_the_old_pictures_stay_until_the_copy_has_them() -> void:
	var view: StillView = _view()
	view.show_place("rack")
	_draw_all(view)
	_drawn += 1
	while not view.is_ready():
		view.advance(0.1)
	var store: SubViewport = view._stores["rack/day"]
	view._cover_up()
	view.show_place("garage")
	view.show_place("computer")
	equal(store.size, view.picture_size(), "the copy still needs the rack")
	view._draw_next()
	_drawn += 1
	view._draw_next()
	equal(store.size, DrawnFrame.IDLE_SIZE, "now the memory goes back")
	await _close_view(view)


func test_a_view_at_rest_keeps_no_memory_and_draws_again() -> void:
	var view: StillView = _view()
	view.show_place("rack")
	_draw_all(view)
	while not view.is_ready():
		view.advance(0.1)
	view.rest()
	tree.root.remove_child(view)
	for store: SubViewport in view._stores.values() + [view._view, view._live_view]:
		equal(store.size, DrawnFrame.IDLE_SIZE, "each picture gives its memory back")
	equal([view.shown_place(), view.is_ready(), view.has_view("garage")], ["garage", false, false], "the view starts from black again")
	tree.root.add_child(view)
	view.refresh()
	_draw_all(view)
	while view.is_covered():
		view.advance(0.1)
	check(view.is_ready() and view.has_view("garage") and view.has_view("computer"), "all pictures are there again")
	equal(view._stores["garage/day"].size, view.picture_size(), "with their full size")
	await _close_view(view)


func test_the_bench_draws_nothing_after_the_player_left() -> void:
	var bench: WorldBench = WorldBench.new()
	bench.size = Vector2(640.0, 360.0)
	tree.root.add_child(bench)
	bench._draw_scene()
	for mode: SubViewport.UpdateMode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_ALWAYS]:
		bench._view.size = Vector2i(640, 360)
		bench._view.render_target_update_mode = mode
		bench._process(0.01)
		equal([bench._view.size, bench._view.render_target_update_mode], [DrawnFrame.IDLE_SIZE, SubViewport.UPDATE_DISABLED], "no picture in the small size")
	bench._draw_scene()
	equal([bench._view.size, bench._view.render_target_update_mode], [Vector2i(640, 360), SubViewport.UPDATE_ONCE], "and the picture comes back with the player")
	bench.queue_free()
	await frames(1)


## A new size of the window during a move: the last picture of the camera shows until the still
## pictures are there, and a new size would make it black.
func test_the_last_picture_of_a_move_keeps_its_size() -> void:
	var view: StillView = _view()
	_draw_all(view)
	var before: Vector2i = view._live_view.size
	view.set_live(true)
	view.set_live_alpha(1.0)
	view.pause_live()
	view.size = Vector2(1280.0, 720.0)
	view.advance(1.0)
	_draw_all(view)
	equal([view._live_view.size, view._stores["garage/day"].size], [before, view.picture_size()], "only the still pictures are new")
	view.set_live(false)
	equal(view.live_alpha(), 0.0, "the end of the move takes the picture away, also after a pause")
	for turn: int in 5:
		_drawn += 1
		view._draw_next()
	equal(view._live_view.size, StillView.whole_size(Vector2(640.0, 360.0)), "the next move has the new size")
	await _close_view(view)


## A store with a new size is empty. In 0.2 seconds after a new size, a different place can need its
## pictures, and then the garage was black until the next change.
func test_a_new_size_makes_new_pictures_for_each_place() -> void:
	var view: StillView = _view()
	_draw_all(view)
	check(view.has_view("garage") and view.has_view("computer"), "both are ready")
	view.size = Vector2(1280.0, 720.0)
	view.want_view("rack")
	view._draw_next()
	_drawn += 1
	view._draw_next()
	check(not view.has_view("garage") and not view.has_view("computer"), "their stores are empty now")
	var before: int = view.layers_drawn
	_draw_all(view)
	equal(view.layers_drawn - before, 3 * GarageWorld.LAYERS.size(), "all three places draw again")
	await _close_view(view)


func test_the_old_picture_covers_a_room_that_gets_a_new_size() -> void:
	var view: StillView = _view()
	_draw_all(view)
	while not view.is_ready():
		view.advance(0.1)
	var store: SubViewport = view._stores["garage/day"]
	var old: Vector2i = store.size
	view.size = Vector2(1280.0, 720.0)
	view.want_view("rack")
	while store.size == old and view.is_busy():
		view._draw_next()
		_drawn += 1
	check(view.is_covered() and view.cover_alpha() == 1.0, "nobody sees the empty pictures")
	while not view.has_view("garage"):
		equal(view.cover_alpha(), 1.0, "until the new ones are there")
		view._draw_next()
		_drawn += 1
	view.advance(1.0)
	check(not view.is_covered(), "and then the copy goes")
	await _close_view(view)


## The full screen has a different shape. The areas of a place come from the stage, which gets the
## new size after the place.
func test_the_things_of_a_place_follow_a_new_size_of_the_window() -> void:
	var main: Main = await start()
	var bench: WorldBench = main.stage.bench
	var workshop: WorkshopScene = main.scenes["workshop"]
	var rack: RackScene = main.scenes["rack"]
	main.show_scene("workshop")
	await arrive(main)
	for window: Vector2i in [Vector2i(2940, 1846), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		tree.root.size = window
		await frames(3)
		near(workshop.list.position.distance_to(bench.list_rect().position), 0.0, 1.0, "the list is on its paper at %s" % window)
		near(workshop.sheet.position.distance_to(bench.sheet_rect().position), 0.0, 1.0, "the plan is on the wall at %s" % window)
	main.show_scene("rack")
	await arrive(main)
	for window: Vector2i in [Vector2i(2940, 1846), Vector2i(1280, 720)]:
		tree.root.size = window
		await frames(3)
		var spot: Control = rack.places[0]
		var want: Rect2 = main.stage.shelf.free_rect(0) if rack.places[0].machine_id == 0 else main.stage.shelf.machine_rect(rack.places[0].machine_id)
		near(spot.position.distance_to(want.position), 0.0, 1.0, "the place of the rack at %s" % window)
	await close(main)


## A strip of tape holds each low corner of the sheet on the wall. The text and the buttons are beside it.
func test_nothing_on_the_wall_sheet_touches_the_tape() -> void:
	var main: Main = await start()
	var workshop: WorkshopScene = main.scenes["workshop"]
	# The longest values of a PC with the best parts.
	var many: Dictionary[String, String] = {"now": "1,115", "full": "1,239 of 1,450", "speed": "120 of 123.4",
			"memory": "96 of 128", "model": "12.5", "tokens": "397", "price": "$12,460.00"}
	main.show_scene("workshop")
	await arrive(main)
	for is_large: bool in [false, true]:
		main.settings.choose("large_text", is_large)
		for window: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1024, 768), Vector2i(1920, 1080)]:
			tree.root.size = window
			await frames(4)
			for name: String in many:
				workshop.sheet._labels[name].text = many[name]
			workshop.sheet.fit()
			await frames(2)
			var paper: Rect2 = main.stage.bench.sheet_rect()
			for name: String in many:
				var value: Label = workshop.sheet._labels[name]
				check(value.global_position.x + value.size.x <= paper.end.x + main.stage.global_position.x, "the value %s is on the paper at %s, large %s" % [name, window, is_large])
				check(value.get_theme_font_size("font_size") >= 12, "and a person can read it: %d" % value.get_theme_font_size("font_size"))
			var before: Label = null
			for name: String in many:
				var value: Label = workshop.sheet._labels[name]
				if before != null:
					var wide: float = before.get_theme_font("font").get_string_size(before.text,
							HORIZONTAL_ALIGNMENT_LEFT, -1.0, before.get_theme_font_size("font_size")).x
					var gap: float = value.global_position.x - before.global_position.x - wide
					check(gap >= 14.0, "a clear gap before %s at %s, large %s: %.1f" % [name, window, is_large, gap])
				before = value
			var things: Array[Control] = [workshop.sheet.name_field, workshop.hint_label]
			things.append_array(workshop.sheet._labels.values())
			for button: Button in [workshop.buy_button, workshop.finish_button]:
				if button.is_visible_in_tree():
					things.append(button)
			for tape: PackedVector3Array in BenchLayout.wall_tape_corners():
				var seen: PackedVector2Array = PackedVector2Array()
				for corner: Vector3 in tape:
					seen.append(BenchLayout.project(corner, main.stage.bench.size))
				for thing: Control in things:
					var area: Rect2 = Rect2(thing.global_position - main.stage.global_position, thing.size)
					check(Geometry2D.intersect_polygons(seen, Ink.corners(area)).is_empty(), "%s is beside the tape at %s, large %s: %s, %s" % [thing, window, is_large, area, seen])
	main.settings.choose("large_text", false)
	await close(main)


## The game starts at the door. The pictures of the garage, and its reflection, come after the door shows.
func test_the_place_that_shows_gets_its_pictures_first() -> void:
	var view: StillView = _view()
	view.show_place("door")
	equal(view._queue[0], "door/" + GarageWorld.LAYERS[0], "the door is the first one")
	var turns: int = 0
	while not view.has_view("door") and turns < 500:
		view._draw_next()
		_drawn += 1
		turns += 1
	check(view.world.has_mirror_work(), "the reflection of the room waits")
	equal(view.layers_drawn, GarageWorld.LAYERS.size(), "nothing else drew before the door")
	_draw_all(view)
	check(not view.world.has_mirror_work() and view.has_view("garage"), "then the garage comes, with its reflection")
	await _close_view(view)


## With fewer places than its lamps need, the engine draws the shadows again in each frame of a move.
func test_each_lamp_has_a_place_for_its_shadow_while_the_camera_moves() -> void:
	for world: StillWorld in [HallWorld.new(), OfficeWorld.new(), GarageWorld.new()] as Array[StillWorld]:
		var name: String = world.get_script().get_global_name()
		var view: StillView = StillView.new()
		view.size = Vector2(640.0, 360.0)
		view.set_world(world)
		tree.root.add_child(view)
		view._set_up()
		while world.has_work():
			world.do_work()
		var wanted: int = 0
		for light: Light3D in world.find_children("*", "Light3D", true, false):
			if light.shadow_enabled and light is not DirectionalLight3D:
				# The engine uses two places for a lamp that shines to each side.
				wanted += 2
		for quarter: int in 4:
			equal(view._live_view.get_positional_shadow_atlas_quadrant_subdiv(quarter), Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16, "%s: a quarter has 16 places" % name)
		check(wanted > 0 and wanted <= 64, "%s: the lamps need %d places" % [name, wanted])
		equal(view._live_view.positional_shadow_atlas_size, StillView.LIVE_SHADOWS, "%s: the size" % name)
		view.queue_free()
		await frames(1)
