extends TestCase
## Tests of the way between the garage and the office on the stage.

const SIZE: Vector2 = Vector2(1280.0, 720.0)


func _stage(has_office: bool = true) -> WorldStage:
	var s: GameState = GameState.create(Catalog.new(), 1)
	if has_office:
		s.open_office()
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
