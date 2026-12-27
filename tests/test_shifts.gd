extends TestCase
## The day and the night shift of the racks in the hall.

## 10:00 on a day of the test, which is in the day shift.
const START: int = 40 * 24 + 10
const EVENING: int = 40 * 24 + 21
const MORNING: int = 41 * 24 + 8
const TRAIN: Machine.Job = Machine.Job.TRAIN
const SERVE: Machine.Job = Machine.Job.SERVE
const IDLE: Machine.Job = Machine.Job.IDLE
const RENT: Machine.Job = Machine.Job.RENT

var _events: Array[Dictionary] = []


func test_the_night_comes_from_the_curve_of_the_api() -> void:
	equal([ShiftPlan.night_start(), ShiftPlan.night_end(), ShiftPlan.night_hours()], [21, 8, 11], "the hours")
	for hour: int in ApiDesk.DAY:
		equal(ShiftPlan.is_night(hour), hour >= 21 or hour < 8, "the hour %d" % hour)
		equal(ShiftPlan.is_change(hour), hour == 21 or hour == 8, "a change at %d" % hour)
		check(not ShiftPlan.is_night(hour) or ApiDesk.curve(hour) < ApiDesk.MIDDLE, "few requests at %d" % hour)


## The clock says when a run of the game really ends.
func test_the_clock_of_a_training_at_night() -> void:
	equal(ShiftPlan.clock_hours(21, 11.0), 11.0, "one night")
	equal(ShiftPlan.clock_hours(10, 11.0), 22.0, "the day before it")
	equal(ShiftPlan.clock_hours(10, 12.0), 36.0, "one hour of the second night")
	near(ShiftPlan.clock_hours(7, 1.5), 14.5, 1e-9, "two hours in two nights")
	equal(ShiftPlan.clock_hours(7, 0.0), 0.0, "nothing left")
	var s: GameState = _hall(1, 2)
	_shift(s)
	_go_to(s, EVENING)
	var run: TrainingRun = s.runs[0]
	# Two nights only: dust makes a server slow after many days.
	run.done_hours = run.total_hours - 15.0 * s.run_speed(run)
	var end: int = s.hour + ceili(ShiftPlan.clock_hours(s.hour, 15.0))
	_go_to(s, end - 1)
	check(_run(s) != null, "one hour before")
	s.step_hour()
	check(_run(s) == null, "at this hour")


func test_the_time_left_has_the_waiting_in_it() -> void:
	var s: GameState = _hall(1, 2)
	_shift(s)
	var shift: ShiftPlan.Shift = s.shift_plan.find(1)
	shift.run.done_hours = shift.run.total_hours - 15.0
	# From 10:00: 11 hours to the evening, a night with 11 hours, a day with 13, and 4 hours more.
	near(s.shift_plan.hours_left(s, shift), 39.0, 0.01, "in the day")
	_go_to(s, EVENING + 1)
	near(s.shift_plan.hours_left(s, shift), 27.0, 0.01, "after one hour of the night")
	for machine: Machine in s.machines:
		_break(machine)
	equal(s.shift_plan.hours_left(s, shift), INF, "no server works, so there is no end")


func test_a_rack_says_why_it_has_no_shift() -> void:
	var s: GameState = _state()
	check(s.start_shift(1).contains("hall"), "no hall")
	s = _hall(1)
	check(s.start_shift(2).contains("no rack"), "no such rack")
	s.live_model_id = 0
	check(s.start_shift(1).contains("release a model"), "no live model")
	equal(s.shift_plan.shifts.size(), 0, "a refused command changes nothing")
	check(not s.end_shift(1).is_empty() and not s.end_night_training(1).is_empty(), "nothing to end")
	check(not s.start_night_training(1, "Owl", 0.1, 1.0).is_empty(), "no shift, no night")


func test_the_servers_serve_in_the_day_and_train_at_night() -> void:
	var s: GameState = _hall(1, 2)
	_shift(s)
	equal(_jobs(s), [SERVE, SERVE], "the day")
	equal([s.runs.size(), s.shift_plan.waiting_runs(s).size()], [0, 1], "the training waits")
	_go_to(s, EVENING - 1)
	equal(_jobs(s), [SERVE, SERVE], "before 21:00")
	s.step_hour()
	equal(_jobs(s), [TRAIN, TRAIN], "at 21:00")
	equal([s.runs.size(), s.runs[0].machine_ids.size(), s.runs[0].done_hours], [1, 2, 0.0], "one run of two servers")
	_go_to(s, MORNING - 1)
	equal(_jobs(s), [TRAIN, TRAIN], "before 08:00")
	s.step_hour()
	equal(_jobs(s), [SERVE, SERVE], "at 08:00")
	equal(s.runs.size(), 0, "no run in the day")
	near(_run(s).done_hours, float(ShiftPlan.night_hours()), 1e-6, "one night of work")
	_go_to(s, MORNING + 12)
	near(_run(s).done_hours, float(ShiftPlan.night_hours()), 1e-6, "the day changes nothing")
	_go_to(s, MORNING + 24)
	near(_run(s).done_hours, 2.0 * ShiftPlan.night_hours(), 1e-6, "the second night")


func test_a_command_at_night_works_at_once() -> void:
	var s: GameState = _hall(1, 2)
	s.hour = EVENING + 2
	equal(s.start_shift(1), "", "a shift")
	equal(_jobs(s), [SERVE, SERVE], "with no training they serve at night too")
	equal(s.start_night_training(1, "Owl", 0.1, 20.0), "", "a training")
	equal(_jobs(s), [TRAIN, TRAIN], "it starts")
	check(s.start_night_training(1, "Bat", 0.1, 1.0).contains("Owl"), "one training for each rack")
	equal(s.end_night_training(1), "", "the end of it")
	equal([_jobs(s), s.runs.size(), s.models.size()], [[SERVE, SERVE], 0, 1], "they serve, and there is no model")
	s.start_night_training(1, "Owl", 0.1, 20.0)
	equal(s.end_shift(1), "", "the end of the shift")
	equal([_jobs(s), s.runs.size(), s.shift_plan.shifts.size()], [[SERVE, SERVE], 0, 0], "the work of the day goes on")
	_go_to(s, EVENING + 30)
	equal(_jobs(s), [SERVE, SERVE], "no change any more")


func test_a_training_at_night_has_the_rules_of_each_training() -> void:
	var s: GameState = _hall(1, 1)
	s.start_shift(1)
	check(not s.start_night_training(1, " ", 0.1, 1.0).is_empty(), "no name")
	check(not s.start_night_training(1, "Owl", 0.0, 1.0).is_empty(), "no size")
	check(not s.start_night_training(1, "Owl", 0.1, NAN).is_empty(), "no text")
	check(s.start_night_training(1, "Owl", 2.0, 1.0).contains("memory"), "too large for the cards")
	check(s.start_night_training(1, "Owl", 0.1, 90.0).contains("drives"), "too much text for the drives")
	equal(_run(s), null, "a refused command changes nothing")
	var id: int = s._next_id
	equal(s.start_night_training(1, " Owl ", 0.1, 1.0), "", "a training")
	equal([_run(s).model.name, _run(s).model.id], ["Owl", id], "its model")


## The hours of the work are the ones of the same team in one long run.
func test_a_night_is_as_fast_as_any_other_run() -> void:
	var s: GameState = _hall(1, 4)
	_shift(s)
	_go_to(s, EVENING)
	near(s.runs[0].total_hours, ModelMath.train_hours(0.1, 20.0, s.team_tflops(s.runs[0].machine_ids)), 1e-6, "the network counts")
	equal(s.buy_switch(100, Site.HALL), "", "a faster switch")
	near(s.runs[0].total_hours, ModelMath.train_hours(0.1, 20.0, s.team_tflops(s.runs[0].machine_ids)), 1e-6, "with the new switch")


func test_the_training_ends_in_the_night() -> void:
	var s: GameState = _hall(1, 2)
	_shift(s)
	_go_to(s, EVENING)
	s.runs[0].done_hours = s.runs[0].total_hours - 1.5
	s.step_hour()
	equal(_jobs(s), [TRAIN, TRAIN], "half an hour is left")
	s.step_hour()
	equal(_jobs(s), [SERVE, SERVE], "they serve for the rest of the night")
	equal([s.models.size(), s.runs.size(), _run(s)], [2, 0, null], "the model is ready")
	equal(_events.filter(func(e: Dictionary) -> bool: return e["type"] == "training_done").size(), 1, "one event")
	_go_to(s, EVENING + 26)
	equal(_jobs(s), [SERVE, SERVE], "the next night has no training")
	equal(s.start_night_training(1, "Bat", 0.1, 20.0), "", "the next one")
	equal(_jobs(s), [TRAIN, TRAIN], "it starts")


func test_a_new_live_model_must_fit_the_servers_of_the_night() -> void:
	var s: GameState = _hall(1, 1)
	_shift(s)
	_go_to(s, EVENING)
	var large: AiModel = _model(s, 5.0)
	check(s.release(large.id).contains("memory"), "too large for the morning: " + s.release(large.id))
	var small: AiModel = _model(s, 0.2)
	equal(s.release(small.id), "", "one that fits")
	_go_to(s, MORNING)
	equal([_jobs(s), s.live_model_id], [[SERVE], small.id], "the servers serve the new one")


## No command takes the model off the market, but the shift must hold without one.
func test_with_no_live_model_the_servers_wait_in_the_day() -> void:
	var s: GameState = _hall(1, 1)
	_shift(s)
	_go_to(s, EVENING)
	s.live_model_id = 0
	_go_to(s, MORNING)
	equal(_jobs(s), [IDLE], "nothing to serve")
	_go_to(s, EVENING + 24)
	equal(_jobs(s), [TRAIN], "the training goes on")


func test_a_server_with_a_dead_part_keeps_its_shift() -> void:
	var s: GameState = _hall(1, 2)
	_shift(s)
	_go_to(s, EVENING)
	var broken: Machine = s.machines[0]
	_break(broken)
	s.step_hour()
	check(_run(s).done_hours > 0.0 and _run(s).done_hours < 1.0, "the other one works alone")
	_go_to(s, MORNING)
	equal([_jobs(s), broken.is_on], [[SERVE, SERVE], false], "its job for later")
	s.inventory.append(broken.dead_part)
	equal(s.swap_part(broken.id), "", "a new part")
	equal([broken.job, broken.is_on], [SERVE, true], "it serves with the others")
	_break(s.machines[1])
	_break(broken)
	_go_to(s, EVENING + 25)
	equal(s.runs.size(), 1, "the run is there with no power")
	check(_read(s, s.to_dict()) != null, "and the save loads")


func test_a_rack_with_no_power_loses_nothing() -> void:
	var s: GameState = _hall(1, 2)
	_shift(s)
	_go_to(s, EVENING + 3)
	var before: float = _run(s).done_hours
	s.find_site(Site.HALL).rack(1).breaker_on = false
	PowerRules._turn_off(s, Site.HALL, 1)
	_go_to(s, MORNING + 2)
	equal([_run(s).done_hours, _jobs(s)], [before, [SERVE, SERVE]], "it waits, and the shift changes")
	check(not s.machines[0].is_on, "no power")
	equal(s.reset_breaker(Site.HALL, 1), "", "the breaker")
	check(s.machines[0].is_on and s.machines[1].is_on, "they serve")


## The player stops a server in the night. It is free until the next change.
func test_a_server_that_stops_comes_back_at_the_next_change() -> void:
	var s: GameState = _hall(1, 2)
	_shift(s)
	_go_to(s, EVENING + 2)
	var done: float = _run(s).progress()
	s.stop(s.machines[0].id)
	s.stop(s.machines[1].id)
	equal([_jobs(s), s.runs.size()], [[IDLE, IDLE], 0], "both are free")
	near(_run(s).progress(), done, 1e-9, "the progress stays")
	_go_to(s, MORNING - 1)
	equal(_jobs(s), [IDLE, IDLE], "until the morning")
	s.step_hour()
	equal(_jobs(s), [SERVE, SERVE], "the next change")
	_go_to(s, EVENING + 24)
	near(s.runs[0].progress(), done, 1e-9, "the training goes on")


func test_a_job_by_hand_comes_before_the_shift() -> void:
	var s: GameState = _hall(1, 3)
	_shift(s)
	for index: int in 2:
		s.stop(s.machines[index].id)
	equal(s.rent_out(s.machines[0].id), "", "a rental")
	equal(s.start_training(s.machines[1].id, "Mine", 0.1, 20.0), "", "a training by hand")
	_go_to(s, EVENING)
	equal(_jobs(s), [RENT, TRAIN, TRAIN], "the night")
	equal(_run(s).machine_ids, [s.machines[2].id], "only the third one works on the night job")
	_go_to(s, MORNING)
	equal(_jobs(s), [RENT, TRAIN, SERVE], "the morning")
	equal(s.runs.map(func(run: TrainingRun) -> String: return run.model.name), ["Mine"], "the run by hand goes on")
	s.stop(s.machines[0].id)
	_go_to(s, EVENING + 24)
	equal(_jobs(s), [TRAIN, TRAIN, TRAIN], "a free one comes back")


func test_a_server_leaves_the_rack() -> void:
	var s: GameState = _hall(1, 2)
	_shift(s)
	_go_to(s, EVENING + 2)
	check(not s.take_apart(s.machines[0].id).is_empty(), "it is busy")
	s.stop(s.machines[0].id)
	equal(s.take_apart(s.machines[0].id), "", "apart")
	equal(_run(s).machine_ids, [s.machines[0].id], "the other one goes on")
	s.stop(s.machines[0].id)
	equal(s.sell_machine(s.machines[0].id), "", "sold")
	_go_to(s, EVENING + 30)
	check(_run(s) != null and _run(s).progress() > 0.0, "an empty rack keeps the training")
	_add(s, 1)
	_go_to(s, EVENING + 48)
	equal([_jobs(s), s.runs.size()], [[TRAIN], 1], "a new server goes on with it")


func test_a_server_that_is_too_small_serves_at_night() -> void:
	var s: GameState = _hall(1, 1)
	s.catalog.add(TestParts.make("gpu", {"id": "gpu_small", "vram_gb": 1}))
	_add(s, 1, "gpu_small")
	s.start_shift(1)
	equal(s.start_night_training(1, "Owl", 0.1, 20.0), "", "the large one is enough")
	_go_to(s, EVENING)
	equal(_jobs(s), [TRAIN, SERVE], "the night")


## A server whose supply is too small would turn off at each change.
func test_a_weak_server_gets_no_work() -> void:
	var s: GameState = _hall(1, 1)
	s.catalog.add(TestParts.make("gpu", {"id": "gpu_hungry", "watts": 5000}))
	_add(s, 1, "gpu_hungry")
	_shift(s)
	_go_to(s, MORNING + 24)
	equal(_jobs(s), [SERVE, IDLE], "it stays free")
	equal(_events.filter(func(e: Dictionary) -> bool: return e["type"] == "supply_overload"), [], "it does not turn off")


func test_copies_start_with_the_shift() -> void:
	var s: GameState = _hall(2, 1)
	_shift(s)
	equal(s.save_plan(s.machines[0].build, "Bertha"), "", "a plan")
	equal(s.order_copies(s.plan_book.plans[0].id, 4), "", "four copies")
	_go_to(s, 42 * 24 + 7)
	equal(s.machines.size(), 1, "on their way")
	s.step_hour()
	equal(_jobs(s), [SERVE, SERVE, SERVE, SERVE, IDLE], "the ones in rack 1 serve, and rack 2 has no shift")
	_go_to(s, 42 * 24 + 21)
	equal(_jobs(s), [TRAIN, TRAIN, TRAIN, TRAIN, IDLE], "and they train")


func test_only_the_rack_trains_the_model_of_its_night() -> void:
	var s: GameState = _hall(2, 5)
	_shift(s)
	_go_to(s, EVENING)
	check(s.join_problem(s.machines[4].id, _run(s).model.id).contains("rack 1"), "a server of rack 2")
	s.stop(s.machines[0].id)
	equal(s.join_training(s.machines[0].id, _run(s).model.id), "", "a server of rack 1")


func test_two_racks_have_their_own_nights() -> void:
	var s: GameState = _hall(2, 8)
	_shift(s, 2)
	_shift(s, 1)
	equal(s.shift_plan.shifts.map(func(one: ShiftPlan.Shift) -> int: return one.rack), [1, 2], "in the order of the racks")
	_go_to(s, EVENING)
	equal(s.runs.map(func(run: TrainingRun) -> int: return run.machine_ids.size()), [4, 4], "two runs")
	s.end_night_training(2)
	equal(_jobs(s), [TRAIN, TRAIN, TRAIN, TRAIN, SERVE, SERVE, SERVE, SERVE], "one goes on")


# ---------------------------------------------------------------- the contracts

func test_a_contract_is_down_while_the_servers_train() -> void:
	var s: GameState = _hall(1, 1)
	s.serve(s.machines[0].id)
	_contract(s, 10)
	_shift(s)
	_go_to(s, EVENING)
	equal(s.contracts[0].is_down, false, "the day")
	_go_to(s, EVENING + 1)
	equal(s.contracts[0].is_down, true, "the night")
	_go_to(s, MORNING + 1)
	equal([s.contracts[0].is_down, s.contracts[0].down_hours], [false, ShiftPlan.night_hours()], "the morning")


func test_a_contract_that_is_down_each_night_tells_it_one_time() -> void:
	var s: GameState = _hall(1, 2)
	for machine: Machine in s.machines:
		s.serve(machine.id)
	_contract(s, 10)
	_shift(s)
	var told: Callable = func() -> int:
		return _events.filter(func(event: Dictionary) -> bool: return event["type"] == "contract_down").size()
	_go_to(s, EVENING + 1)
	equal(told.call(), 1, "the first night")
	_go_to(s, EVENING + 49)
	equal([told.call(), s.contracts[0].is_down], [1, true], "two nights later, with no change")
	_go_to(s, EVENING + 60)
	equal(s.contracts[0].is_down, false, "the day")
	for machine: Machine in s.machines:
		machine.is_on = false
	s.find_site(Site.HALL).breaker_on = false
	s.step_hour()
	equal(told.call(), 2, "no power in the day is a different fault")
	s.find_site(Site.HALL).breaker_on = true
	for machine: Machine in s.machines:
		machine.is_on = true
	_contract(s, 1)
	_go_to(s, EVENING + 73)
	equal(told.call(), 4, "the player signed one more contract, so both tell it")


# ---------------------------------------------------------------- the save

func test_a_save_keeps_the_training_in_the_day_and_at_night() -> void:
	for hour: int in [MORNING + 3, EVENING + 26]:
		var s: GameState = _hall(2, 5)
		_shift(s)
		_go_to(s, hour)
		var back: GameState = _read(s, s.to_dict())
		check(back != null, "it loads at %d" % hour)
		if back == null:
			continue
		check(_text(back) == _text(s), "the same state at %d" % hour)
		_go_to(s, hour + 30)
		_go_to(back, hour + 30)
		equal([_jobs(back), back.runs.size()], [_jobs(s), s.runs.size()], "and the same work after it")
		near(_run(back).done_hours, _run(s).done_hours, 1e-6, "with the same progress")
		near(back.cash, s.cash, 1e-3, "and the same money")


func test_a_save_with_no_shifts_loads() -> void:
	var s: GameState = _hall(1, 2)
	s.serve(s.machines[0].id)
	var saved: Dictionary = s.to_dict()
	saved.erase("shifts")
	var back: GameState = _read(s, saved)
	check(back != null and back.shift_plan.shifts.is_empty(), "an old save")
	_go_to(back, EVENING + 30)
	equal(_jobs(back), [SERVE, IDLE], "each server keeps its job")


func test_a_damaged_shift_never_stops_a_load() -> void:
	var s: GameState = _hall(2, 5)
	_shift(s)
	_go_to(s, MORNING)
	var good: Dictionary = s.to_dict()["shifts"][0]
	var used: Dictionary = good.duplicate(true)
	used["waits"]["model"]["id"] = s.live_model_id
	for list: Variant in [null, 5, [7], [{}], [{"rack": 9, "model_id": 0, "waits": {}}], [{"rack": 1, "model_id": 0}]]:
		var back: GameState = _read(s, s.to_dict().merged({"shifts": list}, true))
		check(back != null and back.shift_plan.shifts.is_empty(), "no shift from %s" % str(list))
	var twice: GameState = _read(s, s.to_dict().merged({"shifts": [good, good]}, true))
	equal(twice.shift_plan.shifts.size(), 1, "a rack has one shift")
	var other: GameState = _read(s, s.to_dict().merged({"shifts": [used]}, true))
	check(_run(other).model.id != s.live_model_id, "a model with the number of a different one gets a new number")
	check(_read(other, other.to_dict()) != null, "and it loads again")


## The run of the night stays a run if its shift is gone.
func test_a_lost_shift_at_night_leaves_a_run() -> void:
	var s: GameState = _hall(2, 5)
	_shift(s)
	_go_to(s, EVENING)
	var id: int = _run(s).model.id
	var back: GameState = _read(s, s.to_dict().merged({"shifts": []}, true))
	equal([back.shift_plan.shifts.size(), back.runs.size()], [0, 1], "no shift, one run")
	back = _read(s, s.to_dict().merged({"shifts": [{"rack": 2, "model_id": id, "waits": {}}]}, true))
	equal([back.shift_plan.find(2).run, back.runs.size()], [null, 1], "a run of a different rack")


# ---------------------------------------------------------------- the state

func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = START
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


## A company with a live model and a hall. The servers fill the racks from the first one, and they are free.
func _hall(racks: int, servers: int = 0) -> GameState:
	var s: GameState = _state()
	s.open_office()
	s.open_hall()
	for i: int in racks - 1:
		s.find_site(Site.HALL).racks.append(Site.Rack.new())
	s.live_model_id = _model(s, 0.1).id
	_add(s, servers)
	return s


func _add(s: GameState, count: int, card_id: String = "gpu") -> void:
	for i: int in count:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			var part: Part = s.catalog.find({"case": "case_rack", "gpu": card_id}.get(type, type))
			build.place(part)
			s.inventory.append(part.id)
		equal(s.assemble(build, "PC", Site.HALL), "", "a server")


func _model(s: GameState, params_b: float) -> AiModel:
	var model: AiModel = TrainingRules._new_model(s, "Test", params_b, 1.0)
	model.quality = 60.0
	s.models.append(model)
	return model


## A shift with a training that needs many nights.
func _shift(s: GameState, rack: int = 1) -> void:
	equal(s.start_shift(rack), "", "a shift")
	equal(s.start_night_training(rack, "Owl", 0.1, 20.0), "", "a training for the night")


func _contract(s: GameState, users: int) -> void:
	var one: Contract = Contract.new()
	one.id = s._take_id()
	one.customer = ContractBook.CUSTOMERS[0]
	one.users = users
	one.quality = 20
	one.start = s.hour
	one.end = s.hour + Contract.TERM_DAYS * 24
	s.contracts.append(one)


func _run(s: GameState) -> TrainingRun:
	return s.shift_plan.find(1).run


func _break(machine: Machine) -> void:
	machine.dead_part = machine.build.parts_in("gpu")[0].id
	machine.is_on = false


func _go_to(s: GameState, hour: int) -> void:
	while s.hour < hour:
		s.step_hour()


func _jobs(s: GameState) -> Array:
	return s.machines.map(func(machine: Machine) -> Machine.Job: return machine.job)


## JSON can change the last digit of a float, so the text has fewer of them.
func _text(s: GameState) -> String:
	return JSON.stringify(s.to_dict())


## The state as a file gives it: JSON has only floats.
func _read(s: GameState, saved: Dictionary) -> GameState:
	# The store makes whole numbers integers again. A mail with the numbers of the bank needs this.
	var values: Dictionary = SaveStore.new("")._decode(JSON.parse_string(JSON.stringify(saved)))
	return GameState.from_dict(values, s.catalog, s.item_catalog, s.internet.plans)
