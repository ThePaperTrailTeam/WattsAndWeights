extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]

var _changed: int = 0
var _events: Array[Dictionary] = []


func test_temperature() -> void:
	near(RoomPower.temperature(0.0), 20.0, 0.0001, "no load")
	near(RoomPower.temperature(1000.0), 28.0, 0.0001, "1,000 W")


func test_speed_factor() -> void:
	equal(RoomPower.HOT_C, 80.0, "the limit")
	near(RoomPower.speed_factor(20.0), 1.0, 0.0001, "20 C")
	near(RoomPower.speed_factor(80.0), 1.0, 0.0001, "80 C")
	near(RoomPower.speed_factor(90.0), 0.75, 0.0001, "90 C")
	near(RoomPower.speed_factor(100.0), 0.5, 0.0001, "100 C")
	near(RoomPower.speed_factor(150.0), 0.5, 0.0001, "150 C")


func test_the_temperature_of_a_machine() -> void:
	var m: Machine = _add(_state(), {"cpu": {"watts": 28}})
	equal(m.load_watts, 238.0, "watts")
	near(m.temperature(20.0), 28.0, 0.0001, "idle")
	for job: Machine.Job in [Machine.Job.TRAIN, Machine.Job.SERVE]:
		m.job = job
		near(m.temperature(20.0), 61.09, 0.0001, "busy")
		near(m.temperature(35.0), 76.09, 0.0001, "busy in a warm room")
	m.is_on = false
	near(m.temperature(35.0), 35.0, 0.0001, "off")


func test_a_machine_has_a_highest_temperature() -> void:
	var m: Machine = Machine.new()
	m.job = Machine.Job.TRAIN
	m.load_watts = 5000.0
	near(m.temperature(40.0), Machine.HOTTEST_C, 0.0001, "the limit")
	near(RoomPower.speed_factor(Machine.HOTTEST_C), RoomPower.SLOWEST_FACTOR, 0.0001, "the lowest speed")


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
	var s: GameState = _strong(7)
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
	near(model.quality, 16.0, 0.2, "quality")
	equal(s.find_model(model.id), model, "found by id")
	equal(_events, [{
		"type": "training_done", "hour": 253, "name": "Tiny", "quality": 16, "model_id": model.id,
	}] as Array[Dictionary], "one event")
	check(_events[0]["quality"] is int, "a whole number")


func test_two_cards_train_two_times_as_fast() -> void:
	var s: GameState = _state()
	var m: Machine = _add_two_cards(s)
	equal(s.start_training(m.id, "Tiny", 0.1, 2.0), "", "start")
	near(s.runs[0].total_hours, 126.26, 0.1, "half the time")
	equal(s.start_training(m.id, "Tiny", 0.1, 2.0) != "", true, "one machine does one job")


## 800 W are at 98.4 C in a room of 26.4 C, and 275 W more make the room 2.2 C warmer.
func test_a_hot_machine_trains_slower_than_a_cool_one() -> void:
	var s: GameState = _state()
	var cool: Machine = _add(s)
	var hot: Machine = _add(s, {"gpu": {"watts": 645}, "psu": {"capacity_w": 1000}})
	s.start_training(cool.id, "Cool", 0.1, 2.0)
	s.start_training(hot.id, "Hot", 0.1, 2.0)
	near(s.temperature(), 28.6, 0.0001, "the room")
	near(cool.temperature(s.temperature()), 71.725, 0.0001, "the cool machine")
	near(hot.temperature(s.temperature()), 100.6, 0.0001, "the hot machine")
	s.step_hour()
	near(s.find_run(cool.id).done_hours, 1.0, 0.0001, "full speed")
	near(s.find_run(hot.id).done_hours, 0.5, 0.0001, "half the speed")


## The machine is the same. Only the room around it changes.
func test_a_machine_becomes_hot_in_a_warm_room() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	s.start_training(m.id, "Tiny", 0.1, 2.0)
	s.step_hour()
	near(s.runs[0].done_hours, 1.0, 0.0001, "full speed alone")
	_add(s, {"gpu": {"watts": 2725 - 155}, "psu": {"capacity_w": 5000}}).job = Machine.Job.SERVE
	near(s.temperature(), 44.0, 0.0001, "a warm room")
	near(m.temperature(44.0), 87.125, 0.0001, "above the limit")
	s.step_hour()
	near(s.runs[0].done_hours, 1.0 + 1.0 - 7.125 / 20.0 * 0.5, 0.0001, "slower")


func test_a_hot_machine_serves_fewer_users() -> void:
	var s: GameState = _state()
	s.release(_model(s, 0.1, 100.0).id)
	var hot: Machine = _add(s, {"gpu": {"watts": 645}, "psu": {"capacity_w": 1000}})
	s.serve(hot.id)
	near(hot.temperature(s.temperature()), 98.4, 0.0001, "temperature")
	near(s.capacity(), 96.0 * 0.54, 0.0001, "54 percent of the capacity")
	s.serve(_add(s).id)
	near(s.capacity(), 96.0 * 0.5 + 96.0, 0.0001, "the cool machine serves all of its users")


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


func test_market_formulas() -> void:
	near(Market.target_users(10.0, 8.0), 100.0, 0.0001, "quality 10 at 8 dollars")
	near(Market.target_users(20.0, 12.0), 200.0, 0.0001, "two times the quality at its fair price")
	near(Market.target_users(10.0, 16.0), 100.0 * exp(-1.0), 0.0001, "double the fair price")
	equal(Market.target_users(10.0, 0.0), 0.0, "a price of zero")
	equal(Market.target_users(10.0, -8.0), 0.0, "a negative price")
	equal(Market.target_users(0.0, 8.0), 0.0, "no quality")
	near(Market.capacity(192.0, 0.1), 96.0, 0.0001, "one card")
	equal(Market.capacity(192.0, 0.0), 0.0, "no model")


func test_the_fair_price_grows_with_the_quality() -> void:
	near(Market.fair_price(0.0), 4.0, 0.0001, "quality 0")
	near(Market.fair_price(10.0), 8.0, 0.0001, "quality 10")
	near(Market.fair_price(100.0), 44.0, 0.0001, "quality 100")


func test_the_fair_price_gives_the_highest_income() -> void:
	for quality: float in [1.0, 10.0, 55.0, 100.0]:
		var fair: float = Market.fair_price(quality)
		var best: float = fair * Market.target_users(quality, fair)
		for share: float in [0.5, 0.9, 1.1, 2.0]:
			var other: float = fair * share * Market.target_users(quality, fair * share)
			check(best > other, "quality %s at %s of the fair price" % [quality, share])


func test_the_state_gives_the_fair_price_of_the_live_model() -> void:
	var s: GameState = _state()
	equal(s.fair_price(), 0.0, "no live model")
	s.release(_model(s, 0.1, 20.0).id)
	near(s.fair_price(), 12.0, 0.0001, "quality 20")


func test_serve_needs_a_released_model() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	var reason: String = s.serve(m.id)
	check(reason.to_lower().contains("release"), "says what to do: " + reason)
	equal(s.serve_problem(m.id), reason, "the screen gets the same reason")
	check(s.release(1) != "", "unknown model")
	var model: AiModel = _model(s, 0.1, 10.0)
	equal(s.live_model_id, 0, "a new model is not released")
	equal(s.release(model.id), "", "release")
	equal(s.live_model(), model, "live model")
	check(s.release(model.id) != "", "already released")
	equal(s.serve(m.id), "", "serve")
	equal(m.job, Machine.Job.SERVE, "job")
	check(s.serve(m.id) != "", "busy")
	check(s.start_training(m.id, "Other", 0.1, 2.0) != "", "busy")
	check(s.serve(99) != "", "unknown machine")


func test_serve_refuses_a_machine_that_cannot_hold_the_model() -> void:
	var s: GameState = _state()
	s.release(_model(s, 3.1, 50.0).id)
	var reason: String = s.serve(_add(s).id)
	check(reason.contains("6.2") and reason.contains("6.0"), "both numbers: " + reason)
	check(s.serve(_add(s, {"gpu": null}).id).contains("card"), "no card")


func test_release_is_refused_if_a_serving_machine_is_too_small() -> void:
	var s: GameState = _serving(10.0)
	_add(s)
	var small: AiModel = s.live_model()
	var big: AiModel = _model(s, 3.1, 50.0)
	var reason: String = s.release(big.id)
	check(reason.contains("Rig 1"), "names the machine: " + reason)
	check(not reason.contains("Rig 2"), "not the machine that does not serve")
	equal(s.live_model(), small, "the old model stays")
	s.stop(s.machines[0].id)
	equal(s.release(big.id), "", "no machine serves now")


func test_a_serving_machine_with_a_weak_supply_turns_off() -> void:
	var s: GameState = _state()
	s.release(_model(s, 0.1, 10.0).id)
	var weak: Machine = _add(s, {"psu": {"capacity_w": 200}})
	equal(s.serve(weak.id), "", "serve")
	equal(weak.job, Machine.Job.IDLE, "job")
	equal(_events[0]["type"], "supply_overload", "event")


func test_users_rise_5_percent_of_the_gap_each_day() -> void:
	var s: GameState = _serving(10.0)
	# The other companies change the target, and this test asks for the rise.
	s.areas.clear()
	equal(s.serve(_add(s).id), "", "the PCs hold all users")
	_steps(s, 24)
	near(s.users, 5.0, 0.0001, "one day")
	_steps(s, 24 * 200)
	near(s.users, 100.0, 0.01, "200 days")
	check(s.users <= 100.0, "not above the target")


func test_users_fall_20_percent_of_the_gap_each_day() -> void:
	var s: GameState = _serving(10.0)
	s.users = 40.0
	s.stop(s.machines[0].id)
	_steps(s, 24)
	near(s.users, 32.0, 0.0001, "one day")
	equal(s.income_per_hour, 0.0, "no income while nothing serves")
	_steps(s, 24 * 200)
	equal(s.users, 0.0, "at the end there are no users")


func test_users_do_not_stay_above_the_capacity() -> void:
	var s: GameState = _serving(100.0)
	check(s.target_users() > 700.0, "the target is above the capacity")
	near(s.capacity(), 96.0, 0.0001, "capacity")
	_steps(s, 24 * 300)
	check(s.users <= 96.0, "users %s" % s.users)
	s.users = 700.0
	s.step_hour()
	near(s.income_per_hour, 96.0 * 8.0 / 720.0, 0.0001, "only the capacity pays")
	_steps(s, 24 * 30)
	near(s.users, 96.0, 1.0, "back to the capacity")


func test_machines_that_serve_add_their_capacity() -> void:
	var s: GameState = _serving(50.0)
	s.serve(_add(s).id)
	near(s.capacity(), 192.0, 0.0001, "two machines")


func test_a_lower_price_gives_more_users() -> void:
	var low: GameState = _serving(10.0)
	var high: GameState = _serving(10.0)
	equal(low.serve(_add(low).id), "", "the PCs hold all users")
	equal(low.set_price(4.0), "", "low price")
	equal(high.set_price(16.0), "", "high price")
	_steps(low, 24 * 100)
	_steps(high, 24 * 100)
	check(low.users > high.users * 3.0, "%s and %s users" % [low.users, high.users])


func test_set_price_refuses_bad_values() -> void:
	var s: GameState = _state()
	s.set_price(12.5)
	_changed = 0
	for bad: float in [0.0, -5.0, NAN, INF, -INF, 0.99, 1001.0]:
		check(s.set_price(bad) != "", "price %s" % bad)
		equal(s.price, 12.5, "old price after %s" % bad)
	equal(_changed, 0, "no signal")
	equal(s.set_price(1.0), "", "lowest")
	equal(s.set_price(1000.0), "", "highest")


## Users leave slowly. If these 40 users paid 1,000 dollars until they left, they would pay
## about 6,000 dollars. That is more than one year of normal income.
func test_a_sudden_high_price_does_not_pay() -> void:
	var s: GameState = _serving(10.0)
	s.users = 40.0
	s.step_hour()
	var normal: float = s.income_per_hour
	near(normal, 40.0 * 8.0 / 720.0, 0.002, "normal income")
	s.set_price(1000.0)
	s.step_hour()
	check(s.income_per_hour <= normal + 0.0001, "income %s" % s.income_per_hour)
	near(s.paying_users(), 0.0, 0.0001, "nobody accepts the price")


func test_money_of_one_hour() -> void:
	var s: GameState = _serving(10.0)
	s.users = 40.0
	s.step_hour()
	near(s.cost_per_hour, 0.275 * 0.15, 0.000001, "electricity")
	near(s.cash, 1000.0 + s.income_per_hour - s.cost_per_hour, 0.0001, "cash")
	near(s.net_per_second(), (s.income_per_hour - s.cost_per_hour) * 2.4, 0.0001, "at 1x")


## The player works during a pause, so the numbers must not wait for the next hour.
func test_the_rates_follow_a_command_at_once() -> void:
	var s: GameState = _serving(10.0)
	near(s.cost_per_hour, 0.275 * 0.15, 0.000001, "busy")
	s.stop(s.machines[0].id)
	near(s.cost_per_hour, 0.275 * 0.15 * 0.15, 0.000001, "idle")


func test_a_tripped_breaker_pays_and_costs_nothing() -> void:
	var s: GameState = _serving(10.0)
	s.users = 40.0
	_add(s, {"gpu": {"watts": 4000}, "psu": {"capacity_w": 9000}}).job = Machine.Job.TRAIN
	s.step_hour()
	check(not s.breaker_on, "tripped")
	equal(s.income_per_hour, 0.0, "income")
	equal(s.cost_per_hour, 0.0, "cost")
	equal(s.cash, 1000.0, "cash")
	check(s.users < 40.0, "users leave")
	check(s.serve(_add(s).id).contains("breaker"), "no start without power")


func test_the_first_dollar_comes_one_time() -> void:
	var s: GameState = TestParts.no_events(_serving(10.0))
	var earned: float = 0.0
	while earned < 1.0 and s.hour < 1000:
		equal(_events.size(), 0, "no event before one dollar")
		s.step_hour()
		earned += s.income_per_hour
	equal(_events, [{
		"type": "first_dollar", "hour": s.hour, "name": "Model",
	}] as Array[Dictionary], "the event")
	_steps(s, 1000)
	equal(_events.size(), 1, "one time")


func test_the_game_continues_with_negative_cash() -> void:
	var s: GameState = TestParts.no_events(_state())
	s.catalog.add(TestParts.make("gpu", {"id": "cheap", "price": 1, "launch": "2019-01-01"}))
	_add(s)
	s.cash = 0.01
	_steps(s, Rescue.HOURS - 1)
	equal(s.hour, Rescue.HOURS - 1, "the hours before the help")
	check(s.cash < 0.0, "negative cash")
	equal(_count("cash_negative"), 1, "one event")
	equal(_events[0]["type"], "cash_negative", "type")
	equal(_events[0]["cash"], -1, "a whole number below zero")
	check(s.buy("cheap") != "", "no purchase")


func test_negative_cash_can_come_again_after_it_was_above_zero() -> void:
	var s: GameState = _state()
	_add(s)
	s.catalog.add(TestParts.make("gpu", {"id": "junk", "price": 0.1, "launch": "2019-01-01"}))
	s.cash = 0.01
	_steps(s, 24)
	s.inventory.append("junk")
	s.sell_part("junk")
	check(s.cash < 0.0, "still negative")
	_steps(s, 24)
	equal(_count("cash_negative"), 1, "no second event while the cash stays below zero")
	s.sell_machine(s.machines[0].id)
	check(s.cash > 0.0, "above zero")
	_add(s)
	s.cash = 0.0
	_steps(s, 24)
	equal(_count("cash_negative"), 2, "a second event")


func test_first_model_pays() -> void:
	var s: GameState = _state()
	# 235 W under load, as a real PC with a GTX 1060.
	var none: Dictionary = {"watts": 0}
	var m: Machine = _add(s, {
		"cpu": {"watts": 65}, "gpu": {"watts": 120}, "cooler": none, "memory": none,
		"storage": none, "motherboard": none,
	})
	equal(m.load_watts, 235.0, "watts")
	s.start_training(m.id, "First", 0.1, 2.0)
	_steps(s, 253)
	equal(s.release(s.models[0].id), "", "release")
	equal(s.serve(m.id), "", "serve")
	var before: float = s.cash
	var electricity: float = 0.0
	for i: int in 24 * 60:
		s.step_hour()
		electricity += s.cost_per_hour
	var income: float = s.cash - before + electricity
	check(income > electricity * 2.0, "income %s, electricity %s" % [income, electricity])


## One machine that serves a model of 0.1 billion parameters. Its capacity is 96 users.
func _serving(quality: float) -> GameState:
	var s: GameState = _state()
	var m: Machine = _add(s)
	s.release(_model(s, 0.1, quality).id)
	equal(s.serve(m.id), "", "serve")
	return s


## Adds a model that is ready.
func _model(s: GameState, params_b: float, quality: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = 1000 + s.models.size()
	model.name = "Model"
	model.params_b = params_b
	model.tokens_b = 2.0
	model.quality = quality
	s.models.append(model)
	return model


## `count` busy machines, each with one card of 450 W.
func _strong(count: int) -> GameState:
	var s: GameState = _state()
	for i: int in count:
		_add(s, {"gpu": {"watts": 450}, "psu": {"capacity_w": 750}}).job = Machine.Job.SERVE
	return s


## The number of events of one type.
func _count(type: String) -> int:
	return _events.filter(func(event: Dictionary) -> bool: return event["type"] == type).size()


func _steps(s: GameState, count: int) -> void:
	for i: int in count:
		s.step_hour()


func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1, null, TestLines.unlimited())
	s.cash = 1000.0
	s.changed.connect(func() -> void: _changed += 1)
	# The goals and the achievements have tests of their own.
	s.happened.connect(func(event: Dictionary) -> void:
		if not event["type"] in ["goal_done", "record"]:
			_events.append(event))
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
