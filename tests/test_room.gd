extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]

var _selected: Array[int] = []
var _bench: int = 0
var _breaker: int = 0


# ---------------------------------------------------------------- places

func test_the_shelves_have_eight_places_that_do_not_overlap() -> void:
	equal(RoomPlan.place_count(), GameState.MAX_MACHINES, "one place for each machine")
	for a: int in RoomPlan.place_count():
		check(RoomPlan.RACK.encloses(RoomPlan.place(a)), "place %d is on the shelves" % a)
		check(not RoomPlan.tag(a).intersects(RoomPlan.place(a)), "tag %d is below its place" % a)
		for b: int in range(a + 1, RoomPlan.place_count()):
			check(not RoomPlan.place(a).intersects(RoomPlan.place(b)), "places %d and %d" % [a, b])
			check(not RoomPlan.tag(a).intersects(RoomPlan.tag(b)), "tags %d and %d" % [a, b])


func test_the_right_third_of_the_room_has_no_machine() -> void:
	var limit: float = RoomPlan.BLOCK.x * 2.0 / 3.0
	for index: int in RoomPlan.place_count():
		check(RoomPlan.place(index).end.x <= limit, "place %d" % index)
	check(RoomPlan.BENCH.end.x <= limit and RoomPlan.BREAKER.end.x <= limit, "the things to click")


func test_a_wide_room_shows_more_wall_on_the_two_sides() -> void:
	equal(RoomPlan.origin(Vector2(1280.0, 664.0)), Vector2.ZERO, "16:9")
	equal(RoomPlan.origin(Vector2(1728.0, 664.0)), Vector2(224.0, 0.0), "3840 x 1600")
	equal(RoomPlan.origin(Vector2(1280.0, 904.0)), Vector2(0.0, 240.0), "4:3 has more wall above")


func test_the_day_has_light_and_the_night_has_none() -> void:
	equal(RoomPlan.daylight(0.0), 0.0, "midnight")
	equal(RoomPlan.daylight(12.0), 1.0, "noon")
	equal(RoomPlan.daylight(36.0), 1.0, "noon of the next day")
	check(RoomPlan.daylight(7.0) > 0.0 and RoomPlan.daylight(7.0) < 1.0, "the morning")


# ---------------------------------------------------------------- machines

func test_the_room_shows_each_machine_of_the_state() -> void:
	var state: GameState = _state(3)
	var room: RoomView = _room(state)
	for machine: Machine in state.machines:
		var view: MachineView = room.machine_view(machine.id)
		check(view != null, "machine %d has a picture" % machine.id)
		equal(view.part_views().size(), TYPES.size(), "one picture for each part")
		equal(room.machine_tag(machine.id).title(), machine.name, "the tag has the name")
	equal(room.place_of(1), 0, "the first machine has the first place")
	equal(room.place_of(3), 2, "the third machine has the third place")
	equal(room.machine_view(99), null, "no machine with this id")
	room.free()


func test_the_card_of_a_machine_does_not_cover_its_cooler() -> void:
	var room: RoomView = _room(_state(1))
	var view: MachineView = room.machine_view(1)
	var card: PartView = _part(view, "gpu")
	var cooler: PartView = _part(view, "cooler")
	var middle: float = cooler.position.y + cooler.size.y / 2.0
	check(card.position.y + PartView.PAD > middle, "the card starts below the fan of the cooler")
	check(Rect2(Vector2.ZERO, view.size).grow(PartView.PAD).encloses(
			Rect2(card.position, card.size)), "the card is in the case")
	room.free()


func test_the_room_never_changes_the_state() -> void:
	var state: GameState = _state(2)
	state.machines[0].job = Machine.Job.SERVE
	var before: Dictionary = state.to_dict()
	var room: RoomView = _room(state)
	room.set_clock_speed(100.0)
	room._process(1.0)
	room.machine_spot(1).pressed.emit()
	room.breaker_spot().pressed.emit()
	equal(state.to_dict(), before, "the state after the room showed it")
	room.free()


func test_a_machine_keeps_its_place_when_a_different_machine_goes() -> void:
	var state: GameState = _state(3)
	var room: RoomView = _room(state)
	state.machines.remove_at(0)
	state.changed.emit()
	equal(room.machine_view(1), null, "the first machine is not in the room")
	equal(room.place_of(2), 1, "the second machine")
	equal(room.place_of(3), 2, "the third machine")
	_add(state)
	state.changed.emit()
	equal(room.place_of(4), 0, "a new machine takes the free place")
	room.free()


func test_the_tag_shows_the_job_and_the_progress() -> void:
	var state: GameState = _state(1)
	var machine: Machine = state.machines[0]
	var idle: Dictionary = RoomView.job_line(machine, null, true)
	equal(idle["text"], "Idle", "idle")
	equal(idle["progress"], -1.0, "no bar with no run")
	machine.job = Machine.Job.SERVE
	equal(RoomView.job_line(machine, null, true)["text"], "Serving", "serve")
	machine.job = Machine.Job.TRAIN
	var run: TrainingRun = TrainingRun.new()
	run.total_hours = 200.0
	run.done_hours = 85.0
	var train: Dictionary = RoomView.job_line(machine, run, true)
	equal(train["text"], "Training 42 %", "train")
	near(train["progress"], 0.425, 0.0001, "the bar")
	machine.is_on = false
	equal(RoomView.job_line(machine, run, true)["text"], "Off", "off")
	equal(RoomView.job_line(machine, run, false)["text"], "No power", "the breaker is off")


func test_a_click_gives_a_signal() -> void:
	var state: GameState = _state(2)
	var room: RoomView = _room(state)
	room.machine_selected.connect(func(id: int) -> void: _selected.append(id))
	room.bench_selected.connect(func() -> void: _bench += 1)
	room.breaker_selected.connect(func() -> void: _breaker += 1)
	_click(room.machine_spot(2))
	equal(_selected, [2] as Array[int], "the machine")
	equal(room.selected_machine_id, 2, "the room keeps the selection")
	check(room.machine_spot(2).selected and not room.machine_spot(1).selected, "the outline")
	room.selected_machine_id = 0
	check(not room.machine_spot(2).selected, "no selection")
	_click(room.bench_spot())
	_click(room.breaker_spot())
	equal([_bench, _breaker], [1, 1], "the workbench and the breaker panel")
	room.free()


func test_the_empty_garage_says_what_to_do() -> void:
	var state: GameState = _state(0)
	var room: RoomView = _room(state)
	check(room.shows_bench_hint(), "the room points to the workbench")
	_add(state)
	state.changed.emit()
	check(not room.shows_bench_hint(), "no hint with a machine")
	room.free()


# ---------------------------------------------------------------- start

func test_a_machine_of_a_loaded_game_is_on_at_once() -> void:
	var room: RoomView = _room(_state(1))
	var view: MachineView = room.machine_view(1)
	equal(view.mode(), MachineView.Mode.ON, "on")
	check(not view.is_starting(), "no start plays")
	for part: PartView in view.part_views():
		equal(part.light_level(), 1.0, "the lights of %s are on" % part.part.type)
	near(view.wall_light().a, 0.5 + 0.5 * 0.06, 0.001, "the light on the wall")
	room.free()


func test_the_first_start_plays_in_order_and_takes_six_seconds() -> void:
	var state: GameState = _state(0)
	var room: RoomView = _room(state)
	_add(state)
	state.changed.emit()
	var view: MachineView = room.machine_view(1)
	check(view.is_starting(), "the start plays")
	equal(room.machine_tag(1).job(), "Starting", "the tag")
	_run(room, 1.0)
	equal(_lit_types(view), [] as Array[String], "after 1 second, only the fans turn")
	check(_part(view, "gpu").fan_spin() > 0.0, "the fans turn")
	_run(room, 1.0)
	equal(_lit_types(view), ["psu"] as Array[String], "after 2 seconds")
	_run(room, 1.6)
	equal(
			_lit_types(view),
			["cooler", "cpu", "memory", "motherboard", "psu", "storage"] as Array[String],
			"after 3.6 seconds")
	equal(view.wall_light().a, 0.0, "no light on the wall")
	_run(room, 1.5)
	equal(
			_lit_types(view).size(), TYPES.size(),
			"after 5.1 seconds, the lights of each part are on")
	check(view.wall_light().a > 0.0 and view.is_starting(), "the light on the wall grows")
	_run(room, 1.1)
	equal(view.mode(), MachineView.Mode.ON, "after 6.2 seconds")
	equal(room.machine_tag(1).job(), "Idle", "the tag")
	room.free()


func test_the_first_start_plays_one_time() -> void:
	var state: GameState = _state(0)
	var room: RoomView = _room(state)
	var machine: Machine = _add(state)
	state.changed.emit()
	_run(room, MachineView.START_SECONDS + 0.1)
	machine.is_on = false
	state.changed.emit()
	equal(room.machine_view(1).mode(), MachineView.Mode.OFF, "off")
	machine.is_on = true
	state.changed.emit()
	_run(room, MachineView.RESTART_SECONDS + 0.1)
	equal(room.machine_view(1).mode(), MachineView.Mode.ON, "the second start is short")
	room.free()


func test_the_load_of_the_power_supply_is_the_real_load() -> void:
	var state: GameState = _state(1)
	var machine: Machine = state.machines[0]
	machine.job = Machine.Job.TRAIN
	var room: RoomView = _room(state)
	var supply: PartView = _part(room.machine_view(1), "psu")
	near(supply.load, machine.load_watts / machine.supply_watts, 0.0001, "under load")
	check(_part(room.machine_view(1), "gpu").load < 1.0, "a normal job is not red")
	room.free()


# ---------------------------------------------------------------- breaker

func test_a_trip_makes_all_dark_at_once_and_the_fans_stop_in_2_7_seconds() -> void:
	var state: GameState = _state(3)
	state.machines[0].job = Machine.Job.TRAIN
	var room: RoomView = _room(state)
	equal(room.lamp_level(), 1.0, "the lamp is on")
	_trip(state)
	equal(room.lamp_level(), 0.0, "the lamp is off")
	check(room.shows_breaker_hint(), "the room points to the panel")
	equal(room.machine_tag(1).job(), "No power", "the tag")
	for id: int in [1, 2, 3]:
		var view: MachineView = room.machine_view(id)
		equal(view.mode(), MachineView.Mode.OFF, "machine %d is off" % id)
		equal(view.wall_light().a, 0.0, "no light on the wall")
		for part: PartView in view.part_views():
			equal(part.light_level(), 0.0, "no light")
	_run(room, 2.6)
	check(
			_part(room.machine_view(1), "gpu").fan_spin() > 0.0,
			"a fast fan turns after 2.6 seconds")
	check(
			_part(room.machine_view(2), "gpu").fan_spin() > 0.0,
			"a slow fan turns after 2.6 seconds")
	_run(room, 0.2)
	equal(_part(room.machine_view(1), "gpu").fan_spin(), 0.0, "the fast fan stops")
	equal(_part(room.machine_view(2), "gpu").fan_spin(), 0.0, "the slow fan stops")
	equal(room.lamp_level(), 0.0, "the lamp stays off")
	room.free()


func test_a_reset_starts_the_machines_one_after_the_other() -> void:
	var state: GameState = _state(3)
	var room: RoomView = _room(state)
	_trip(state)
	_run(room, 3.0)
	state.breaker_on = true
	for machine: Machine in state.machines:
		machine.is_on = true
	state.changed.emit()
	check(not room.shows_breaker_hint(), "no hint")
	_run(room, 0.5)
	equal(room.lamp_level(), 1.0, "the lamp is on first")
	equal(
			_modes(room),
			[MachineView.Mode.WAITING, MachineView.Mode.WAITING, MachineView.Mode.WAITING],
			"after 0.5 seconds")
	_run(room, 0.3)
	equal(
			_modes(room),
			[MachineView.Mode.STARTING, MachineView.Mode.WAITING, MachineView.Mode.WAITING],
			"after 0.8 seconds")
	_run(room, 0.4)
	equal(
			_modes(room),
			[MachineView.Mode.STARTING, MachineView.Mode.STARTING, MachineView.Mode.WAITING],
			"after 1.2 seconds")
	_run(room, 3.0)
	equal(
			_modes(room), [MachineView.Mode.ON, MachineView.Mode.ON, MachineView.Mode.ON],
			"at the end")
	room.free()


func test_a_game_that_loads_with_the_breaker_off_is_dark() -> void:
	var state: GameState = _state(1)
	state.breaker_on = false
	state.machines[0].is_on = false
	var room: RoomView = _room(state)
	equal(room.lamp_level(), 0.0, "the lamp")
	equal(room.machine_view(1).mode(), MachineView.Mode.OFF, "the machine")
	check(room.shows_breaker_hint(), "the hint")
	room.free()


# ---------------------------------------------------------------- clock

func test_the_parts_follow_the_speed_of_the_clock() -> void:
	var room: RoomView = _room(_state(1))
	room.set_clock_speed(0.0)
	var card: PartView = _part(room.machine_view(1), "gpu")
	equal(card.clock_speed, 0.0, "a pause")
	var before: float = card.fan_angle()
	_run(room, 0.5)
	equal(card.fan_angle(), before, "the fans do not turn in a pause")
	room.set_clock_speed(30.0)
	equal(card.fan_blur(), card.fan_spin(), "the fans are a disc in a time-lapse")
	room.free()


func test_the_window_follows_the_hour_but_not_faster_than_the_time_lapse() -> void:
	var state: GameState = _state(0)
	state.hour = 10
	var room: RoomView = _room(state)
	equal(room.shown_hour(), 10.0, "the hour of the state")
	room.set_clock_speed(1.0)
	state.hour = 11
	for frame: int in 60:
		room._process(1.0 / 60.0)
	check(
			room.shown_hour() > 10.9 and room.shown_hour() < 13.5,
			"it follows the state: %s" % room.shown_hour())
	room.set_clock_speed(100.0)
	var before: float = room.shown_hour()
	room._process(0.5)
	near(
			room.shown_hour() - before, RoomPlan.HOURS_PER_SECOND_MAX * 0.5, 0.001,
			"half a second of time-lapse")
	room.free()


# ---------------------------------------------------------------- events

func test_the_first_line_of_an_event_is_the_fact() -> void:
	equal(EventToast.split("Fact.\nJoke."), PackedStringArray(["Fact.", "Joke."]), "two lines")
	equal(EventToast.split("  Fact only. "), PackedStringArray(["Fact only.", ""]), "one line")
	equal(
			EventToast.split("Fact.\nJoke one.\nJoke two."),
			PackedStringArray(["Fact.", "Joke one.\nJoke two."]), "three lines")


func test_a_long_event_stays_longer() -> void:
	equal(EventToast.seconds_for("Short."), EventToast.SECONDS_MIN, "the shortest time")
	var middle: String = "x".repeat(160)
	near(EventToast.seconds_for(middle), 12.0, 0.001, "160 letters")
	equal(EventToast.seconds_for("x".repeat(2000)), EventToast.SECONDS_MAX, "the longest time")


func test_events_stack_and_go_away_after_their_time() -> void:
	var toast: EventToast = EventToast.new()
	toast.show_event("First fact.\nFirst joke.", false)
	toast.show_event("Second fact.", true)
	toast.show_event("", true)
	equal(toast.card_count(), 2, "two cards, and no card for an empty text")
	equal(toast.card(0).fact, "First fact.", "the fact")
	equal(toast.card(0).joke, "First joke.", "the joke")
	check(toast.card(1).important and not toast.card(0).important, "the important event")
	toast._process(EventToast.SECONDS_MIN - 0.1)
	equal(toast.card_count(), 2, "before the time ends")
	toast._process(0.2)
	toast._process(EventToast.FADE + 0.01)
	equal(toast.card_count(), 0, "after the time ends")
	toast.free()


func test_a_card_waits_while_the_pointer_is_on_it() -> void:
	var toast: EventToast = EventToast.new()
	toast.show_event("Fact.", false)
	toast.card(0).mouse_entered.emit()
	toast._process(60.0)
	equal(toast.card_count(), 1, "the card stays")
	toast.card(0).mouse_exited.emit()
	toast._process(EventToast.SECONDS_MIN + 0.1)
	toast._process(EventToast.FADE + 0.01)
	equal(toast.card_count(), 0, "the card goes")
	toast.free()


func test_a_click_closes_a_card() -> void:
	var toast: EventToast = _toast_in_tree()
	toast.show_event("Fact.", false)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	toast.card(0).gui_input.emit(click)
	toast._process(EventToast.FADE + 0.01)
	equal(toast.card_count(), 0, "the card is closed")
	toast.free()


func test_more_events_than_places_wait_for_a_place() -> void:
	var toast: EventToast = EventToast.new()
	for index: int in EventToast.MAX_CARDS + 2:
		toast.show_event("Fact %d." % index, false)
	equal(toast.card_count(), EventToast.MAX_CARDS, "the cards")
	equal(toast.waiting_count(), 2, "the events that wait")
	toast.dismiss(toast.card(0))
	equal(toast.card_count(), EventToast.MAX_CARDS, "the next event takes the place")
	equal(toast.card(EventToast.MAX_CARDS - 1).fact, "Fact %d." % EventToast.MAX_CARDS, "in order")
	equal(toast.waiting_count(), 1, "one event waits")
	toast.free()


# ---------------------------------------------------------------- helpers

func _state(count: int) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	for index: int in count:
		_add(state)
	return state


## A machine with one of each part. It is on and idle.
func _add(state: GameState) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		build.place(TestParts.make(type))
	var machine: Machine = Machine.new()
	machine.id = 1
	for other: Machine in state.machines:
		machine.id = maxi(machine.id, other.id + 1)
	machine.id = maxi(
			machine.id, state.machines.size() + 1 if state.machines.is_empty() else machine.id)
	machine.name = "PC %d" % machine.id
	machine.build = build
	machine.is_on = state.breaker_on
	state.machines.append(machine)
	return machine


## A room in the scene tree, with the size of the game at 1280 x 720.
func _room(state: GameState) -> RoomView:
	var room: RoomView = RoomView.new()
	room.size = RoomPlan.BLOCK
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.bind(state)
	return room


func _toast_in_tree() -> EventToast:
	var toast: EventToast = EventToast.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(toast)
	return toast


func _trip(state: GameState) -> void:
	state.breaker_on = false
	for machine: Machine in state.machines:
		machine.is_on = false
	state.changed.emit()


## Lets real time pass in the room, in small steps as frames do.
func _run(room: RoomView, seconds: float) -> void:
	var steps: int = ceili(seconds / 0.05)
	for step: int in steps:
		var delta: float = seconds / float(steps)
		room._process(delta)
		for id: int in [1, 2, 3, 4, 5, 6, 7, 8]:
			var view: MachineView = room.machine_view(id)
			if view != null:
				if view.is_processing():
					view._process(delta)
				for part: PartView in view.part_views():
					if part.is_processing():
						part._process(delta)


func _click(spot: Hotspot) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	spot._gui_input(click)


func _part(view: MachineView, type: String) -> PartView:
	for part: PartView in view.part_views():
		if part.part.type == type:
			return part
	return null


## The types of the parts whose lights are on, in the order of the alphabet.
func _lit_types(view: MachineView) -> Array[String]:
	var types: Array[String] = []
	for part: PartView in view.part_views():
		if part.lit and part.powered:
			types.append(part.part.type)
	types.sort()
	return types


func _modes(room: RoomView) -> Array:
	return [room.machine_view(1).mode(), room.machine_view(2).mode(), room.machine_view(3).mode()]
