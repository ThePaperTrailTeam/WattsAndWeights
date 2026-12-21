extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]

var _changed: int = 0
var _events: Array[Dictionary] = []


func test_temperature() -> void:
	near(RoomPower.temperature(0.0), 20.0, 0.0001, "no load")
	near(RoomPower.temperature(1000.0), 28.0, 0.0001, "1,000 W")


func test_heat_factor() -> void:
	near(RoomPower.heat_factor(20.0), 1.0, 0.0001, "20 C")
	near(RoomPower.heat_factor(35.0), 1.0, 0.0001, "35 C")
	near(RoomPower.heat_factor(45.0), 0.75, 0.0001, "45 C")
	near(RoomPower.heat_factor(55.0), 0.5, 0.0001, "55 C")
	near(RoomPower.heat_factor(70.0), 0.5, 0.0001, "70 C")


func test_an_idle_machine_draws_15_percent() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	equal(m.load_watts, 275.0, "the load of the test machine")
	near(s.power_watts(), 275.0 * 0.15, 0.0001, "idle")
	m.job = Machine.Job.SERVE
	near(s.power_watts(), 275.0, 0.0001, "busy")
	m.is_on = false
	equal(s.power_watts(), 0.0, "off")


func test_one_strong_card_does_not_trip_the_breaker() -> void:
	var s: GameState = _strong(1)
	s.step_hour()
	check(s.breaker_on, "the breaker is on")
	check(s.machines[0].is_on, "the machine is on")
	equal(_events.size(), 0, "no event")
	equal(s.hour, 1, "one hour later")


func test_eight_strong_cards_trip_the_breaker() -> void:
	var s: GameState = _strong(8)
	equal(s.power_watts(), 4840.0, "watts")
	s.step_hour()
	check(not s.breaker_on, "the breaker is off")
	for m: Machine in s.machines:
		check(not m.is_on, "the machine is off")
		equal(m.job, Machine.Job.SERVE, "the machine keeps its job")
	equal(s.power_watts(), 0.0, "no power")
	equal(s.hour, 1, "the time continues")
	equal(_events, [{
		"type": "breaker_tripped", "hour": 1, "watts": 4840, "limit": 3680,
	}] as Array[Dictionary], "one event")
	s.step_hour()
	equal(_events.size(), 1, "it cannot trip again while it is off")


func test_the_limit_itself_does_not_trip_the_breaker() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s, {"gpu": {"watts": 3680 - 155}, "psu": {"capacity_w": 5000}})
	m.job = Machine.Job.SERVE
	equal(s.power_watts(), 3680.0, "exactly the limit")
	s.step_hour()
	check(s.breaker_on, "the breaker is on")


## A text that says "3680 W of 3680 W" does not explain a trip.
func test_the_event_never_shows_the_limit_as_the_load() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s, {"gpu": {"watts": 3680.2 - 155}, "psu": {"capacity_w": 5000}})
	m.job = Machine.Job.SERVE
	s.step_hour()
	equal(_events[0]["watts"] if _events.size() == 1 else 0, 3681, "watts")


func test_reset_trips_again_if_nothing_changes() -> void:
	var s: GameState = _strong(8)
	check(s.reset_breaker() != "", "refused while the breaker is on")
	s.step_hour()
	_changed = 0
	equal(s.reset_breaker(), "", "reset")
	equal(_changed, 1, "one signal")
	check(s.breaker_on, "the breaker is on")
	check(s.machines[0].is_on, "the machines are on")
	s.step_hour()
	check(not s.breaker_on, "it trips again")
	equal(_events.size(), 2, "two events")


func test_a_machine_that_is_made_without_power_is_off() -> void:
	var s: GameState = _strong(8)
	s.step_hour()
	var m: Machine = _add(s)
	check(not m.is_on, "off")
	s.reset_breaker()
	check(m.is_on, "on after the reset")


func test_a_step_signals_one_time() -> void:
	var s: GameState = _strong(8)
	_changed = 0
	s.step_hour()
	equal(_changed, 1, "one signal")


## A listener that sends a command sees a state that is complete.
func test_a_listener_can_reset_the_breaker() -> void:
	var s: GameState = _strong(8)
	var listener: Callable = func(_event: Dictionary) -> void:
		equal(s.hour, 1, "the hour is complete")
		s.reset_breaker()
	s.happened.connect(listener)
	s.step_hour()
	# The listener holds the state, and the state holds the listener.
	s.happened.disconnect(listener)
	check(s.breaker_on, "the breaker is on")
	equal(_events.size(), 1, "one event")


func test_a_run_ends_after_its_hours_and_gives_a_model() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	equal(s.start_training(m.id, "  Tiny  ", 0.1, 2.0), "", "start")
	equal(m.job, Machine.Job.TRAIN, "job")
	equal(s.runs.size(), 1, "one run")
	var run: TrainingRun = s.find_run(m.id)
	near(run.total_hours, 252.5, 0.1, "4.4 TFLOPS at 0.3")
	near(run.loss(), 10.0, 0.0001, "the loss at the start")
	_steps(s, 252)
	equal(s.models.size(), 0, "not ready after 252 hours")
	near(run.progress(), 252.0 / 252.5, 0.001, "progress")
	s.step_hour()
	equal(s.runs.size(), 0, "no run")
	equal(s.find_run(m.id), null, "no run on the machine")
	equal(m.job, Machine.Job.IDLE, "the machine is free")
	equal(s.models.size(), 1, "one model")
	var model: AiModel = s.models[0]
	equal(model.name, "Tiny", "name")
	equal(model.params_b, 0.1, "size")
	equal(model.tokens_b, 2.0, "tokens")
	near(model.quality, 10.0, 0.2, "quality")
	equal(s.find_model(model.id), model, "found by id")
	equal(_events, [{
		"type": "training_done", "hour": 253, "name": "Tiny", "quality": 10, "model_id": model.id,
	}] as Array[Dictionary], "one event")
	check(_events[0]["quality"] is int, "a whole number")


func test_two_cards_train_two_times_as_fast() -> void:
	var s: GameState = _state()
	var m: Machine = _add_two_cards(s)
	equal(s.start_training(m.id, "Tiny", 0.1, 2.0), "", "start")
	near(s.runs[0].total_hours, 126.26, 0.1, "half the time")
	equal(s.start_training(m.id, "Tiny", 0.1, 2.0) != "", true, "one machine does one job")


func test_a_hot_room_is_slower() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s, {"gpu": {"watts": 2500 - 155}, "psu": {"capacity_w": 5000}})
	s.start_training(m.id, "Tiny", 0.1, 2.0)
	near(s.temperature(), 40.0, 0.0001, "temperature")
	s.step_hour()
	near(s.runs[0].done_hours, 0.875, 0.0001, "one hour of work at 40 C")


func test_a_model_that_is_too_large_is_refused() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	var reason: String = s.start_training(m.id, "Big", 1.0, 2.0)
	check(reason.contains("19.2") and reason.contains("6.0"), "both numbers: " + reason)
	equal(s.training_problem(m.id, "Big", 1.0, 2.0), reason, "the screen gets the same reason")
	equal(m.job, Machine.Job.IDLE, "the machine is free")
	equal(s.runs.size(), 0, "no run")
	# 0.3125 x 19.2 is 6 GB, all the memory of the card.
	equal(s.start_training(m.id, "Fits", 0.3125, 2.0), "", "a model that just fits")


## A text that says "needs 6.0 GB, but has 6.0 GB" does not explain the refusal.
func test_the_memory_message_never_shows_two_equal_numbers() -> void:
	var s: GameState = _state()
	var reason: String = s.start_training(_add(s).id, "Big", 0.3126, 2.0)
	check(reason.contains("6.1"), "rounds up: " + reason)


func test_training_refuses_bad_values() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	for bad: float in [0.0, -1.0, NAN, INF, -INF]:
		check(s.start_training(m.id, "Bad", bad, 2.0) != "", "size %s" % bad)
		check(s.start_training(m.id, "Bad", 0.1, bad) != "", "tokens %s" % bad)
	check(s.start_training(m.id, "Bad", 0.1, 1e308) != "", "a run with no end")
	check(s.start_training(m.id, "Bad", 1e-320, 1e-10) != "", "a run with no work")
	check(s.start_training(m.id, "  ", 0.1, 2.0) != "", "no name")
	check(s.start_training(m.id + 1, "Bad", 0.1, 2.0) != "", "unknown machine")
	equal(s.runs.size(), 0, "no run")


func test_a_machine_with_no_card_cannot_train() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s, {"gpu": null})
	var reason: String = s.start_training(m.id, "Tiny", 0.1, 2.0)
	check(reason.contains("card"), "says why: " + reason)


func test_a_run_survives_a_breaker_trip() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	s.start_training(m.id, "Tiny", 0.1, 2.0)
	_steps(s, 10)
	var strong: Machine = _add(s, {"gpu": {"watts": 4000}, "psu": {"capacity_w": 9000}})
	strong.job = Machine.Job.SERVE
	_steps(s, 5)
	check(not s.breaker_on, "tripped")
	equal(s.runs[0].done_hours, 10.0, "the run waits")
	var reason: String = s.start_training(_add(s).id, "Other", 0.1, 2.0)
	check(reason.contains("breaker"), "no start without power: " + reason)
	equal(s.stop(strong.id), "", "a machine can stop without power")
	s.reset_breaker()
	s.step_hour()
	check(s.breaker_on, "the breaker stays on")
	equal(s.runs[0].done_hours, 11.0, "the run continues")


func test_stop_ends_a_run_and_keeps_no_model() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	s.start_training(m.id, "Tiny", 0.1, 2.0)
	_steps(s, 200)
	_changed = 0
	equal(s.stop(m.id), "", "stop")
	equal(_changed, 1, "one signal")
	equal(m.job, Machine.Job.IDLE, "job")
	equal(s.runs.size(), 0, "no run")
	_steps(s, 100)
	equal(s.models.size(), 0, "no model")
	check(s.stop(m.id) != "", "nothing to stop")
	check(s.stop(99) != "", "unknown machine")
	equal(s.sell_machine(m.id), "", "a stopped machine can be sold")


func test_a_weak_supply_turns_off_its_own_machine() -> void:
	var s: GameState = _state()
	var good: Machine = _add(s)
	var weak: Machine = _add(s, {"psu": {"capacity_w": 200}, "cpu": {"watts": 65.4}})
	s.start_training(good.id, "Good", 0.1, 2.0)
	_changed = 0
	equal(s.start_training(weak.id, "Weak", 0.1, 2.0), "", "the job starts")
	equal(_changed, 1, "one signal")
	check(not weak.is_on, "the machine is off")
	equal(weak.job, Machine.Job.IDLE, "job")
	equal(s.find_run(weak.id), null, "no run")
	check(good.is_on and s.find_run(good.id) != null, "the other machine continues")
	check(s.breaker_on, "the breaker is on")
	equal(_events, [{
		"type": "supply_overload", "hour": 0, "machine": "Rig 2", "watts": 276, "capacity": 200,
	}] as Array[Dictionary], "one event")
	s.step_hour()
	equal(_events.size(), 1, "no second event")
	s.start_training(weak.id, "Weak", 0.1, 2.0)
	equal(_events.size(), 2, "a second try fails again")


## The weak supply stops before the load can reach the breaker.
func test_a_weak_supply_does_not_trip_the_breaker() -> void:
	var s: GameState = _state()
	var weak: Machine = _add(s, {"gpu": {"watts": 5000}})
	s.start_training(weak.id, "Weak", 0.1, 2.0)
	s.step_hour()
	check(s.breaker_on, "the breaker is on")
	equal(_events.size(), 1, "one event")


## `count` busy machines, each with one card of 450 W.
func _strong(count: int) -> GameState:
	var s: GameState = _state()
	for i: int in count:
		_add(s, {"gpu": {"watts": 450}, "psu": {"capacity_w": 750}}).job = Machine.Job.SERVE
	return s


func _steps(s: GameState, count: int) -> void:
	for i: int in count:
		s.step_hour()


func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1)
	s.changed.connect(func() -> void: _changed += 1)
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


## Adds a new machine. `changes` has the type of a part, then the changes to that part.
## A type with the value null gets no part.
func _add(s: GameState, changes: Dictionary = {}) -> Machine:
	var number: int = s.machines.size() + 1
	var b: PcBuild = PcBuild.new()
	for type: String in TYPES:
		if changes.has(type) and changes[type] == null:
			continue
		var d: Dictionary = {"id": "%s_%d_%d" % [type, number, s.hour], "launch": "2019-01-01"}
		d.merge(changes.get(type, {}), true)
		var part: Part = TestParts.make(type, d)
		if s.catalog.find(part.id) == null:
			s.catalog.add(part)
		s.inventory.append(part.id)
		equal(b.place(part), null, "place " + type)
	equal(s.assemble(b, "Rig %d" % number), "", "assemble")
	return s.machines.back()


func _add_two_cards(s: GameState) -> Machine:
	var m: Machine = _add(s, {"psu": {"capacity_w": 750}})
	var b: PcBuild = m.build
	b.place(b.parts_in("gpu")[0])
	m.build = b
	return m
