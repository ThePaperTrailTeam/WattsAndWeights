extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]
const PAST: String = "2019-01-01"

var _changed: int = 0
var _events: Array[Dictionary] = []


func test_start() -> void:
	var s: GameState = GameState.create(Catalog.new(), 7)
	equal(s.cash, GameState.START_CASH, "start cash")
	equal(s.hour, 0, "start hour")
	equal(s.inventory.size(), 0, "no part")
	equal(s.machines.size(), 0, "no machine")
	equal(s.rng.seed, 7, "seed")


func test_a_purchase_arrives_in_the_morning() -> void:
	var s: GameState = _state()
	equal(s.next_delivery_hour(), -1, "nothing is on the way")
	equal(s.buy("gpu"), "", "buy")
	equal(s.cash, 900.0, "the money leaves at once")
	equal(s.inventory.size(), 0, "no part yet")
	equal(s.orders, [{"part_id": "gpu", "hour": 8}] as Array[Dictionary], "the order")
	equal(s.next_delivery_hour(), 8, "the first morning")
	_steps(s, 7)
	equal(s.inventory.size(), 0, "no part at 07:00")
	equal(_events.size(), 0, "no event at 07:00")
	_changed = 0
	s.step_hour()
	equal(_changed, 1, "one signal")
	equal(s.inventory, ["gpu"] as Array[String], "the part at 08:00")
	equal(s.orders.size(), 0, "no order")
	equal(s.next_delivery_hour(), -1, "nothing is on the way")
	equal(s.cash, 900.0, "the player pays one time")
	_steps(s, 48)
	equal(s.inventory.size(), 1, "it does not arrive again")
	equal(_events.size(), 1, "one event")


func test_an_order_before_8_arrives_today_and_one_at_8_arrives_tomorrow() -> void:
	for pair: Vector2i in [
			Vector2i(0, 8), Vector2i(7, 8), Vector2i(8, 32), Vector2i(9, 32), Vector2i(23, 32),
			Vector2i(24, 32), Vector2i(31, 32), Vector2i(32, 56)]:
		var s: GameState = _state()
		s.hour = pair.x
		s.buy("gpu")
		equal(s.next_delivery_hour(), pair.y, "an order at hour %d" % pair.x)
		_steps(s, pair.y - pair.x - 1)
		equal(s.inventory.size(), 0, "hour %d: not too early" % pair.x)
		s.step_hour()
		equal(s.inventory.size(), 1, "hour %d: on time" % pair.x)


func test_all_parts_of_one_morning_come_with_one_event() -> void:
	var s: GameState = _state()
	s.buy("gpu")
	_steps(s, 3)
	s.buy("cpu")
	s.buy("gpu")
	equal(s.ordered_count("gpu"), 2, "two cards are on the way")
	equal(s.ordered_count("cooler"), 0, "no cooler is on the way")
	_steps(s, 5)
	equal(s.inventory, ["gpu", "cpu", "gpu"] as Array[String], "all parts")
	equal(_events, [{
		"type": "delivery", "hour": 8, "count": 3, "names": "2 x Test gpu, Test cpu",
	}] as Array[Dictionary], "one event")


## The event is one card on the screen, so a very large delivery has a short text.
func test_a_large_delivery_has_a_short_text() -> void:
	var more: Array[Part] = []
	for index: int in 10:
		more.append(TestParts.make("cpu", {"id": "c%d" % index, "name": "C%d" % index,
				"price": 1, "launch": PAST}))
	var s: GameState = _state(more)
	for part: Part in more:
		s.buy(part.id)
	s.buy("c9")
	_steps(s, 8)
	equal(_events[0]["count"], 11, "all parts count")
	equal(_events[0]["names"], "C0, C1, C2, and 8 more", "three names")


func test_a_part_in_delivery_cannot_be_sold_or_used() -> void:
	var s: GameState = _state()
	s.hour = 10
	for type: String in TYPES:
		s.buy(type)
	var cash: float = s.cash
	_changed = 0
	var reason: String = s.sell_part("gpu")
	check(reason.contains("on its way") and reason.contains("08:00 on 2 January 2020"),
			"says when it arrives: " + reason)
	equal(s.cash, cash, "same cash")
	reason = s.assemble(_build(s), "Rig")
	check(reason.contains("on its way") and reason.contains("Test case"), "says why: " + reason)
	equal(s.assemble_problem(_build(s)), reason, "the screen gets the same reason")
	equal(s.machines.size(), 0, "no machine")
	equal(s.orders.size(), 8, "the orders stay")
	equal(_changed, 0, "no signal")
	_deliver(s)
	equal(s.assemble(_build(s), "Rig"), "", "the parts make a machine now")


func test_the_breaker_does_not_stop_a_delivery() -> void:
	var s: GameState = _state()
	s.breaker_on = false
	s.buy("gpu")
	_steps(s, 8)
	equal(s.inventory, ["gpu"] as Array[String], "the part")


## The new order is after 08:00, so it is for the next morning.
func test_a_listener_can_order_when_a_delivery_comes() -> void:
	var s: GameState = _state()
	var listener: Callable = func(event: Dictionary) -> void:
		if event["hour"] == 8:
			equal(s.inventory.size(), 1, "the part is there")
			s.buy("cpu")
	s.happened.connect(listener)
	s.buy("gpu")
	_steps(s, 8)
	equal(s.next_delivery_hour(), 32, "the next morning")
	_steps(s, 24)
	s.happened.disconnect(listener)
	equal(s.inventory, ["gpu", "cpu"] as Array[String], "both parts")


func test_a_purchase_can_use_the_last_dollar() -> void:
	var s: GameState = _state()
	s.cash = 100.0
	equal(s.buy("gpu"), "", "buy")
	equal(s.cash, 0.0, "no cash left")


func test_a_purchase_that_costs_too_much_changes_nothing() -> void:
	var s: GameState = _state()
	s.cash = 99.999
	var reason: String = s.buy("gpu")
	check(reason.contains("100.00"), "names the price: " + reason)
	check(reason.contains("$0.01 more"), "does not round the cash up: " + reason)
	equal(s.cash, 99.999, "same cash")
	equal(s.inventory.size(), 0, "no part")
	equal(_changed, 0, "no signal")


func test_a_free_part_is_refused_when_the_cash_is_negative() -> void:
	var s: GameState = _state([TestParts.make("cpu", {"id": "free", "price": 0, "launch": PAST})])
	s.cash = -5.0
	check(s.buy("free") != "", "refused")


func test_an_unknown_part_is_not_for_sale() -> void:
	var s: GameState = _state()
	check(s.buy("toaster") != "", "buy")
	check(s.sell_part("toaster") != "", "sell")
	equal(s.cash, 1000.0, "same cash")


func test_a_part_is_for_sale_from_its_launch_date() -> void:
	var s: GameState = _state([TestParts.make("gpu", {"id": "new", "launch": "2020-01-03"})])
	s.hour = 47
	var reason: String = s.buy("new")
	check(reason.contains("3 January 2020"), "names the date: " + reason)
	equal(s.buy_problem("new"), reason, "the shop gets the same reason")
	equal(s.cash, 1000.0, "same cash")
	s.hour = 48
	equal(s.buy_problem("new"), "", "no problem on the launch date")
	equal(s.buy("new"), "", "for sale on the launch date")


func test_a_sold_part_returns_60_percent() -> void:
	var s: GameState = _state()
	s.buy("gpu")
	s.buy("gpu")
	_deliver(s)
	equal(s.sell_part("gpu"), "", "sell")
	near(s.cash, 860.0, 0.0001, "cash")
	equal(s.inventory, ["gpu"] as Array[String], "one part stays")


func test_a_part_that_the_player_does_not_own_cannot_be_sold() -> void:
	var s: GameState = _state()
	check(s.sell_part("gpu") != "", "refused")
	equal(s.cash, 1000.0, "same cash")


func test_assemble_takes_the_parts() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.inventory.append("gpu")
	equal(s.assemble(_build(s), "  Rig  "), "", "assemble")
	equal(s.inventory, ["gpu"] as Array[String], "the second card stays")
	equal(s.machines.size(), 1, "one machine")
	var m: Machine = s.machines[0]
	equal(m.name, "Rig", "name")
	equal(m.job, Machine.Job.IDLE, "job")
	check(m.is_on, "is on")
	equal(s.find_machine(m.id), m, "found by id")
	equal(s.find_machine(m.id + 1), null, "unknown id")


func test_assemble_fails_if_a_part_is_missing() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.sell_part("cpu")
	var reason: String = s.assemble(_build(s), "Rig")
	check(reason.contains("Test cpu"), "names the part: " + reason)
	equal(s.inventory.size(), 7, "the parts stay")
	equal(s.machines.size(), 0, "no machine")


func test_one_part_cannot_be_used_two_times() -> void:
	var s: GameState = _state()
	_buy_all(s)
	var b: PcBuild = _build(s)
	b.place(s.catalog.find("gpu"))
	check(s.assemble(b, "Rig") != "", "two cards, but the player owns one")
	equal(s.inventory.size(), 8, "the parts stay")


func test_assemble_fails_if_the_build_cannot_start() -> void:
	var s: GameState = _state()
	_buy_all(s)
	var b: PcBuild = _build(s)
	b.remove("memory", 0)
	var reason: String = s.assemble(b, "Rig")
	check(reason.contains("memory"), "names the slot: " + reason)
	equal(s.inventory.size(), 8, "the parts stay")


func test_a_machine_needs_a_name() -> void:
	var s: GameState = _state()
	_buy_all(s)
	check(s.assemble(_build(s), "  ") != "", "refused")
	equal(s.machines.size(), 0, "no machine")


## The workbench can use its build again after it makes a machine.
func test_the_machine_has_its_own_build() -> void:
	var s: GameState = _state()
	_buy_all(s)
	var b: PcBuild = _build(s)
	s.assemble(b, "Rig")
	b.remove("gpu", 0)
	equal(s.machines[0].build.parts_in("gpu").size(), 1, "the machine keeps its card")


func test_a_machine_adds_all_its_cards() -> void:
	var m: Machine = Machine.new()
	var b: PcBuild = PcBuild.new()
	b.place(TestParts.make("gpu", {"tflops": 4, "efficiency": 0.5, "vram_gb": 6, "bandwidth_gbs": 100}))
	b.place(TestParts.make("gpu", {"tflops": 10, "efficiency": 0.3, "vram_gb": 11, "bandwidth_gbs": 200}))
	m.build = b
	near(m.speed_tflops, 5.0, 0.0001, "speed")
	equal(m.memory_gb, 17.0, "memory")
	equal(m.bandwidth_gbs, 300.0, "bandwidth")
	equal(m.load_watts, 290.0, "watts")


func test_sell_machine_returns_60_percent() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.assemble(_build(s), "Rig")
	equal(s.sell_machine(s.machines[0].id), "", "sell")
	near(s.cash, 200.0 + 480.0, 0.0001, "cash")
	equal(s.machines.size(), 0, "no machine")


func test_a_busy_machine_cannot_be_sold() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.assemble(_build(s), "Rig")
	for job: Machine.Job in [Machine.Job.TRAIN, Machine.Job.SERVE]:
		s.machines[0].job = job
		var reason: String = s.sell_machine(s.machines[0].id)
		check(reason.contains("stop"), "says stop: " + reason)
		check(reason.contains("Rig"), "names the machine: " + reason)
	equal(s.machines.size(), 1, "the machine stays")
	equal(s.cash, 200.0, "same cash")


func test_take_apart_returns_all_parts() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.inventory.append("gpu")
	s.assemble(_build(s), "Rig")
	_changed = 0
	equal(s.take_apart_problem(s.machines[0].id), "", "no problem")
	equal(s.take_apart(s.machines[0].id), "", "take apart")
	equal(_changed, 1, "one signal")
	equal(s.machines.size(), 0, "no machine")
	equal(s.cash, 200.0, "same cash")
	equal(s.inventory.size(), 9, "all parts and the second card")
	equal(s.inventory.count("gpu"), 2, "two cards")
	equal(s.assemble(_build(s), "Rig"), "", "the parts can make a machine again")


func test_a_busy_machine_cannot_be_taken_apart() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.assemble(_build(s), "Rig")
	var id: int = s.machines[0].id
	for job: Machine.Job in [Machine.Job.TRAIN, Machine.Job.SERVE]:
		s.machines[0].job = job
		var reason: String = s.take_apart(id)
		check(reason.contains("stop") and reason.contains("Rig"), "says why: " + reason)
		equal(s.take_apart_problem(id), reason, "the screen gets the same reason")
	equal(s.machines.size(), 1, "the machine stays")
	equal(s.inventory.size(), 0, "no part comes back")
	check(s.take_apart(99) != "", "unknown machine")


func test_rebuild_changes_the_parts_and_loses_none() -> void:
	var s: GameState = _state([TestParts.make("gpu", {"id": "gpu_2", "launch": PAST})])
	_buy_all(s)
	s.assemble(_build(s), "Rig")
	s.inventory.append("gpu_2")
	var m: Machine = s.machines[0]
	var id: int = m.id
	var b: PcBuild = _build(s)
	b.remove("gpu", 0)
	b.place(s.catalog.find("gpu_2"))
	_changed = 0
	equal(s.rebuild(id, b, "  New  "), "", "rebuild")
	equal(_changed, 1, "one signal")
	equal(s.machines, [m] as Array[Machine], "the same machine")
	equal([m.id, m.name], [id, "New"], "the id stays, and the name is new")
	equal(m.build.parts_in("gpu")[0].id, "gpu_2", "the new card")
	equal(s.inventory, ["gpu"] as Array[String], "the old card is free")
	b.remove("gpu", 0)
	equal(m.build.parts_in("gpu").size(), 1, "the machine has its own build")
	equal(s.rebuild(id, b, "New"), "", "with no card")
	equal(s.inventory, ["gpu", "gpu_2"] as Array[String], "both cards are free")


func test_a_refused_rebuild_changes_nothing() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.assemble(_build(s), "Rig")
	var id: int = s.machines[0].id
	var before: String = JSON.stringify(s.to_dict())
	var two: PcBuild = _build(s)
	two.place(s.catalog.find("gpu"))
	var bare: PcBuild = _build(s)
	bare.remove("cpu", 0)
	for wrong: Array in [[id, two, "Rig"], [id, bare, "Rig"], [id, _build(s), " "], [99, _build(s), "Rig"]]:
		check(not s.rebuild(wrong[0], wrong[1], wrong[2]).is_empty(), "a reason")
	equal(JSON.stringify(s.to_dict()), before, "nothing changed")
	s.machines[0].job = Machine.Job.SERVE
	check(s.rebuild_problem(id, _build(s)).contains("busy"), "a PC at work")


func test_a_rebuild_turns_on_a_pc_with_a_weak_supply() -> void:
	var s: GameState = _state()
	_buy_all(s)
	s.assemble(_build(s), "Rig")
	s.machines[0].is_on = false
	s.rebuild(s.machines[0].id, _build(s), "Rig")
	check(s.machines[0].is_on, "it can try again")
	s.breaker_on = false
	s.rebuild(s.machines[0].id, _build(s), "Rig")
	check(not s.machines[0].is_on, "not with the breaker off")


func test_a_garage_with_a_free_place_is_not_full() -> void:
	equal(GameState.create(Catalog.new(), 1).full_garage_problem(), "", "no machine")


func test_the_garage_holds_eight_machines() -> void:
	var s: GameState = _state()
	s.cash = 100000.0
	for i: int in 8:
		_buy_all(s)
		equal(s.assemble(_build(s), "Rig %d" % i), "", "machine %d" % (i + 1))
	_buy_all(s)
	var reason: String = s.assemble(_build(s), "Rig 9")
	check(reason.contains("8"), "names the limit: " + reason)
	equal(s.assemble_problem(_build(s)), reason, "the screen gets the same reason")
	equal(s.machines.size(), 8, "eight machines")
	check(s.full_garage_problem().contains("8 machines"), s.full_garage_problem())
	equal(s.inventory.size(), 8, "the parts stay")
	s.take_apart(s.machines[0].id)
	equal(s.assemble(_build(s), "Rig 9"), "", "a free place")


func test_an_unknown_machine_cannot_be_sold() -> void:
	check(_state().sell_machine(99) != "", "refused")


func test_ids_are_not_used_again() -> void:
	var s: GameState = _state()
	s.cash = 5000.0
	_buy_all(s)
	s.assemble(_build(s), "A")
	var old: int = s.machines[0].id
	s.sell_machine(old)
	_buy_all(s)
	s.assemble(_build(s), "B")
	check(s.machines[0].id != old, "new id")


func test_date() -> void:
	var s: GameState = _state()
	equal(s.date_text(), "1 January 2020", "hour 0")
	s.hour = 23
	equal(s.date_text(), "1 January 2020", "hour 23")
	s.hour = 24 * 59
	equal(s.date_text(), "29 February 2020", "leap day")
	s.hour = 24 * 366
	equal(s.date_text(), "1 January 2021", "next year")


func test_each_command_signals_one_time() -> void:
	var s: GameState = _state()
	_buy_all(s)
	_changed = 0
	s.assemble(_build(s), "Rig")
	equal(_changed, 1, "assemble")
	s.sell_machine(s.machines[0].id)
	equal(_changed, 2, "sell_machine")
	s.buy("gpu")
	equal(_changed, 3, "buy")
	s.inventory.append("gpu")
	s.sell_part("gpu")
	equal(_changed, 4, "sell_part")
	s.sell_part("gpu")
	equal(_changed, 4, "a refused command gives no signal")


func test_a_basket_is_one_purchase() -> void:
	var s: GameState = _state()
	_changed = 0
	equal(s.buy_all(["case", "gpu", "gpu"] as Array[String]), "", "three parts")
	equal(s.cash, 700.0, "the sum")
	equal(_changed, 1, "one signal")
	equal(s.orders.size(), 3, "three orders")
	equal(s.ordered_count("gpu"), 2, "two cards")
	_deliver(s)
	equal(s.inventory.size(), 3, "all arrive together")


func test_a_basket_buys_all_or_nothing() -> void:
	var late: Part = TestParts.make("gpu", {"id": "late", "launch": "2030-01-01"})
	var s: GameState = _state([late])
	s.cash = 250.0
	_changed = 0
	for ids: Array[String] in [
		[] as Array[String], ["case", "gone"] as Array[String], ["case", "late"] as Array[String],
		["case", "cpu", "gpu"] as Array[String],
	]:
		var reason: String = s.buy_all(ids)
		check(not reason.is_empty(), "%s has a reason" % [ids])
		equal(s.buy_all_problem(ids), reason, "the same reason before the purchase")
		equal(s.cash, 250.0, "%s costs nothing" % [ids])
		equal(s.orders.size(), 0, "%s orders nothing" % [ids])
	equal(_changed, 0, "no signal")
	check(s.buy_all_problem(["case", "cpu", "gpu"] as Array[String]).contains("50.00"), "50 dollars are missing")


func _state(more: Array[Part] = []) -> GameState:
	var c: Catalog = Catalog.new()
	for type: String in TYPES:
		c.add(TestParts.make(type, {"launch": PAST}))
	for part: Part in more:
		c.add(part)
	equal(c.errors.size(), 0, "the test catalog is valid")
	var s: GameState = GameState.create(c, 7, null, TestLines.unlimited())
	s.cash = 1000.0
	s.changed.connect(func() -> void: _changed += 1)
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


func _steps(s: GameState, count: int) -> void:
	for i: int in count:
		s.step_hour()


## Moves the time until all orders are in the inventory.
func _deliver(s: GameState) -> void:
	_steps(s, maxi(s.next_delivery_hour() - s.hour, 0))


func _buy_all(s: GameState) -> void:
	for type: String in TYPES:
		equal(s.buy(type), "", "buy " + type)
	_deliver(s)


func _build(s: GameState) -> PcBuild:
	var b: PcBuild = PcBuild.new()
	for type: String in TYPES:
		equal(b.place(s.catalog.find(type)), null, "place " + type)
	return b
