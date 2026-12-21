extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]
const PAST: String = "2019-01-01"

var _changed: int = 0


func test_start() -> void:
	var s: GameState = _state()
	equal(s.cash, 1000.0, "start cash")
	equal(s.hour, 0, "start hour")
	equal(s.inventory.size(), 0, "no part")
	equal(s.machines.size(), 0, "no machine")
	equal(s.rng.seed, 7, "seed")


func test_a_purchase_moves_cash_to_the_inventory() -> void:
	var s: GameState = _state()
	equal(s.buy("gpu"), "", "buy")
	equal(s.cash, 900.0, "cash")
	equal(s.inventory, ["gpu"] as Array[String], "inventory")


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
	check(reason.contains("99.99 "), "does not round the cash up: " + reason)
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
	equal(_changed, 8, "eight purchases")
	s.assemble(_build(s), "Rig")
	equal(_changed, 9, "assemble")
	s.sell_machine(s.machines[0].id)
	equal(_changed, 10, "sell_machine")
	s.buy("gpu")
	s.sell_part("gpu")
	equal(_changed, 12, "buy and sell_part")
	s.sell_part("gpu")
	equal(_changed, 12, "a refused command gives no signal")


func _state(more: Array[Part] = []) -> GameState:
	var c: Catalog = Catalog.new()
	for type: String in TYPES:
		c.add(TestParts.make(type, {"launch": PAST}))
	for part: Part in more:
		c.add(part)
	equal(c.errors.size(), 0, "the test catalog is valid")
	var s: GameState = GameState.create(c, 7)
	s.changed.connect(func() -> void: _changed += 1)
	return s


func _buy_all(s: GameState) -> void:
	for type: String in TYPES:
		equal(s.buy(type), "", "buy " + type)


func _build(s: GameState) -> PcBuild:
	var b: PcBuild = PcBuild.new()
	for type: String in TYPES:
		equal(b.place(s.catalog.find(type)), null, "place " + type)
	return b
