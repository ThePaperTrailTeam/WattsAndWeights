extends TestCase
## Tests of the ways between the garage, the office, and the hall on the stage.

const SIZE: Vector2 = Vector2(1280.0, 720.0)


func _stage(has_office: bool = true, has_hall: bool = false) -> WorldStage:
	var s: GameState = GameState.create(Catalog.new(), 1)
	if has_office:
		s.open_office()
	if has_hall:
		s.open_hall()
	var stage: WorldStage = WorldStage.new()
	stage.size = SIZE
	stage.bind(s)
	return stage


func test_only_one_room_is_on_the_stage() -> void:
	var stage: WorldStage = _stage()
	check(stage.office == null, "the game makes the office only when somebody goes there")
	stage.go_to("office", true)
	equal([stage.place, stage.site_id, stage.here == stage.office], ["office", Site.OFFICE, true], "the office shows")
	equal([stage.room.get_parent() == null, stage.office.get_parent() == stage], [true, true], "and the garage is away")
	equal(stage.office.size, SIZE, "the office fills the stage")
	equal(stage.office.still().shown_place(), "office", "with its own picture")
	stage.go_to("garage", true)
	equal([stage.here == stage.room, stage.office.get_parent() == null, stage.room.still().shown_place()], [true, true, "garage"], "and back")
	stage.free()


func test_the_computer_and_the_workshop_are_in_the_room_of_the_player() -> void:
	var stage: WorldStage = _stage()
	for place: String in ["computer", "workshop"]:
		stage.go_to("office", true)
		stage.go_to(place, true)
		equal([stage.here == stage.office, stage.office.still().shown_place()], [true, place], "%s of the office" % place)
		stage.go_to("garage", true)
		stage.go_to(place, true)
		equal([stage.here == stage.room, stage.room.still().shown_place()], [true, place], "%s of the garage" % place)
	stage.go_to("computer", true)
	stage.go_to("office", true)
	stage.go_to("computer", true)
	check(stage.office.has_system and not stage.room.has_system, "the system is on the monitor of the office only")
	stage.free()


func test_a_place_that_is_not_there_does_nothing() -> void:
	var stage: WorldStage = _stage(false)
	stage.go_to("office", true)
	equal([stage.place, stage.office == null], ["garage", true], "no office")
	stage.free()
	stage = _stage()
	stage.go_to("rack_1", true)
	equal(stage.place, "rack_1", "the first rack")
	stage.go_to("rack_2", true)
	equal(stage.place, "rack_1", "there is no second one")
	stage.free()


func test_the_bench_stands_in_the_room_that_shows() -> void:
	var stage: WorldStage = _stage()
	equal(stage.bench.way, Vector3.ZERO, "in the garage")
	stage.go_to("workshop", true)
	stage.go_to("office", true)
	equal(stage.bench.way, OfficeLayout.BENCH_WAY, "in the office")
	equal(stage.bench.lamp_power, 1.0, "with light")
	stage._state.find_site(Site.OFFICE).breaker_on = false
	stage._show_bench()
	equal(stage.bench.lamp_power, 0.0, "and with none")
	stage.go_to("garage", true)
	equal([stage.bench.way, stage.bench.lamp_power], [Vector3.ZERO, 1.0], "back in the garage")
	stage.free()


func test_a_new_game_starts_in_the_garage() -> void:
	var stage: WorldStage = _stage()
	stage.go_to("rack_1", true)
	stage.bind(GameState.create(Catalog.new(), 2))
	equal([stage.place, stage.site_id, stage.here == stage.room, stage.room.get_parent() == stage], ["garage", Site.GARAGE, true, true], "the garage")
	stage.free()


func test_each_room_gets_the_settings_and_the_message() -> void:
	var stage: WorldStage = _stage()
	stage.use_settings(false, true)
	stage.is_waiting = true
	stage.go_to("office", true)
	equal([stage.office.motion, stage.office.still().is_low, stage.office.is_waiting], [false, true, true], "the office that comes later has them too")
	stage.is_waiting = false
	stage.use_settings(true, false)
	equal([stage.room.motion, stage.room.still().is_low, stage.room.is_waiting], [true, false, false], "and the garage that is away")
	stage.free()


func test_the_hall_is_a_third_room() -> void:
	var stage: WorldStage = _stage(true, true)
	stage.go_to("office", true)
	check(stage.hall == null, "the game makes the hall only when somebody goes there")
	stage.go_to("hall", true)
	equal([stage.place, stage.site_id, stage.here == stage.hall], ["hall", Site.HALL, true], "the hall shows")
	equal([stage.office.get_parent() == null, stage.hall.get_parent() == stage, stage.rooms().size()], [true, true, 3], "and the office is away")
	equal([stage.hall.still().shown_place(), stage.bench.way], ["hall", HallLayout.BENCH_WAY], "with its own picture and bench")
	stage.go_to("computer", true)
	equal([stage.here == stage.hall, stage.hall.has_system], [true, true], "the computer of the control room")
	stage.go_to("garage", true)
	equal([stage.here == stage.room, stage.site_id, stage.bench.way], [true, Site.GARAGE, Vector3.ZERO], "and back")
	stage.free()


func test_the_hall_has_only_the_racks_that_are_there() -> void:
	var stage: WorldStage = _stage()
	for place: String in WorldStage.HALL_PLACES:
		check(not stage.has_place(place), "no hall, no %s" % place)
	stage.free()
	stage = _stage(true, true)
	for place: String in ["hall", "control", "hall_1"]:
		check(stage.has_place(place), "%s on the first day" % place)
	check(not stage.has_place("hall_2"), "one rack only")
	stage._state.find_site(Site.HALL).racks.append(Site.Rack.new())
	check(stage.has_place("hall_2") and not stage.has_place("rack_2"), "the second rack of the hall is not in the office")
	stage.free()


func test_the_camera_walks_between_the_control_room_and_the_hall() -> void:
	var stage: WorldStage = _stage(true, true)
	for pair: Array in [["computer", "hall_1"], ["hall_1", "computer"], ["control", "hall"], ["workshop", "computer"]]:
		var what: String = "%s to %s" % pair
		stage.go_to("hall", true)
		stage.go_to(pair[0], true)
		stage.go_to(pair[1])
		var still: StillView = stage.here.still()
		check(stage.is_moving() and still.is_live(), "the camera really moves, " + what)
		var spent: float = 0.0
		while stage.is_moving() and spent < 3.0:
			stage.advance(0.02)
			spent += 0.02
		check(spent > 1.0 and spent < 1.6, "%s takes a little more than one second: %.2f" % [what, spent])
		equal([stage.place, still.shown_place(), still.is_live()], [pair[1], pair[1], false], "the end, " + what)
	stage.free()


func test_a_new_game_leaves_the_hall() -> void:
	var stage: WorldStage = _stage(true, true)
	stage.go_to("control", true)
	stage.bind(GameState.create(Catalog.new(), 2))
	equal([stage.place, stage.site_id, stage.here == stage.room], ["garage", Site.GARAGE, true], "the garage")
	stage.free()


## A camera that moves holds back the pictures of the next place, so the screen stayed black for the full time limit.
func test_the_black_way_ends_a_turn_of_the_camera() -> void:
	var stage: WorldStage = _stage(true, true)
	stage.go_to("computer", true)
	stage.go_to("hall", true)
	stage.go_to("computer", true)
	stage.go_to("control")
	var still: StillView = stage.here.still()
	check(stage.is_moving() and still.is_live(), "the camera turns away from the computer")
	# With no screen, the way to a rack is complete at once. So the test starts it here.
	stage.place = "hall_1"
	stage._move = WorldStage.Move.TRAVEL
	stage._show_veil(1.0)
	stage.advance(0.016)
	check(not still.is_live(), "behind the black, the turn is over")
	stage.free()


## Moves the stage until it stands. Gives the seconds of the way.
func _wait(stage: WorldStage) -> float:
	var spent: float = 0.0
	while stage.is_moving() and spent < 10.0:
		stage.advance(0.02)
		spent += 0.02
	return spent


func test_the_lamps_go_on_row_after_row_on_the_first_walk() -> void:
	var stage: WorldStage = _stage(true, true)
	var lit: Array[float] = []
	stage.lamps_lit.connect(func() -> void: lit.append(stage._eye_now.origin.z))
	stage.go_to("hall", false, true)
	var still: StillView = stage.here.still()
	check(stage.is_moving() and still.is_live(), "the player walks")
	check(still.eye().origin.is_equal_approx(HallLayout.FIRST_AT), "from the old door")
	equal([still.weight("day").r, stage.hall.world()._rows], [0.0, [0.0, 0.0, 0.0] as Array[float]], "no lamp is on")
	var most: Array[float] = []
	var last: float = 0.0
	var spent: float = 0.0
	while stage.is_moving() and spent < 10.0:
		stage.advance(0.02)
		spent += 0.02
		var rows: Array[float] = stage.hall.world()._rows
		if not rows.is_empty():
			check(rows[2] >= rows[1] and rows[1] >= rows[0], "the row at the door goes on first: %s" % [rows])
			check(still.weight("day").r >= last, "the hall never gets darker")
			last = still.weight("day").r
			most = rows
	equal(most, [1.0, 1.0, 1.0] as Array[float], "all rows are on")
	equal(lit.size(), 3, "one signal for each row")
	check(spent > 4.0 and spent < 6.0, "some seconds: %.2f" % spent)
	equal([stage.place, still.shown_place(), still.is_live()], ["hall", "hall", false], "the usual view of the hall")
	check(stage.hall.world()._rows.is_empty(), "the rows follow their layer again")
	check(still.weight("day").r >= 1.0, "and the lamps stay on")
	stage.free()


func test_the_end_of_the_first_walk_can_come_at_once() -> void:
	var stage: WorldStage = _stage(true, true)
	var count: Array[int] = [0]
	stage.arrived.connect(func(_place: String) -> void: count[0] += 1)
	stage.go_to("hall", false, true)
	stage.advance(0.02)
	stage.skip()
	equal([stage.is_moving(), stage.hall.still().is_live(), count[0]], [false, false, 1], "the walk is over")
	check(stage.hall.still().weight("day").r >= 1.0 and stage.hall.world()._rows.is_empty(), "all lamps are on")
	stage.free()


func test_a_way_out_of_the_first_walk_leaves_no_dark_hall() -> void:
	for goal: String in ["hall_1", "garage"]:
		var stage: WorldStage = _stage(true, true)
		stage.go_to("hall", false, true)
		stage.advance(0.02)
		stage.go_to(goal)
		_wait(stage)
		equal(stage.place, goal, "the new goal")
		check(stage.hall.world()._rows.is_empty() and not stage._is_first_walk, "no walk is left")
		stage.free()


func test_with_less_motion_the_first_visit_has_no_walk() -> void:
	var stage: WorldStage = _stage(true, true)
	stage.use_settings(false, false)
	stage.go_to("hall", false, true)
	equal([stage.is_moving(), stage.place, stage.hall.still().is_live()], [false, "hall", false], "the hall shows at once")
	stage.free()
	stage = _stage(true, true)
	stage.go_to("hall", true, true)
	check(not stage.is_moving(), "and also in a way at once")
	stage.free()
