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


## `count` busy machines, each with one card of 450 W.
func _strong(count: int) -> GameState:
	var s: GameState = _state()
	for i: int in count:
		_add(s, {"gpu": {"watts": 450}, "psu": {"capacity_w": 750}}).job = Machine.Job.SERVE
	return s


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
