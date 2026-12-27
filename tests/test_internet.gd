extends TestCase
## The internet of the garage: the lines, the fees, the outages, and the ports.

const SEED: int = 77
const DAY: int = 24


## The outages are a pure function, so nothing in a game can move them.
func test_each_outage_is_in_its_own_part_of_the_time() -> void:
	var line: LinePlan = LinePlan.from_dict(TestLines.line("a", {
		"outage_days": 2, "outage_low": 5, "outage_high": 23}))
	var starts: Dictionary[int, bool] = {}
	var lengths: Dictionary[int, bool] = {}
	for part: int in 500:
		var time: Vector2i = Internet.outage(line, SEED, part * 48)
		equal(Internet.outage(line, SEED, part * 48 + 47), time, "each hour of the part has the same one")
		check(time.x >= part * 48 and time.y <= part * 48 + 48, "%s in part %d" % [time, part])
		starts[time.x % 48] = true
		lengths[time.y - time.x] = true
	check(starts.size() > 30, "many hours: %d" % starts.size())
	equal([lengths.keys().min(), lengths.keys().max()], [5, 23], "the shortest and the longest")
	equal(Internet.outage(LinePlan.from_dict(TestLines.line("b")), SEED, 9), Vector2i.ZERO, "no outage")


func test_a_line_with_no_game() -> void:
	var net: Internet = Internet.create(TestLines.three())
	equal([net.plan_id, net.users(), net.is_out()], ["small", 10.0, false], "the first line")
	net.ordered_id = "large"
	equal(net.step(7, SEED, 8), [] as Array[Dictionary], "07:00")
	equal(net.step(8, SEED, 8).size(), 1, "08:00")
	equal(net.users(), 50.0, "the new line")


## The least of the demand, the PCs, and the line pays.
func test_the_line_limits_the_users() -> void:
	var s: GameState = _serving(1)
	near(s.target_users(), 100.0, 1e-6, "the demand")
	near(s.capacity(), 96.0, 1e-6, "the PCs")
	equal([s.line_users(), s.user_limit()], [10.0, "line"], "the line")
	s.users = 40.0
	near(s.paying_users(), 10.0, 1e-9, "only the users of the line pay")
	s.step_hour()
	near(s.income_per_hour, Market.income(10.0, s.price), 1e-9, "the income")
	check(s.users < 40.0, "the other users go away")
	s.internet.plan_id = "large"
	s.price = 16.0
	equal(s.user_limit(), "demand", "a large line and a high price")
	s.stop(s.machines[0].id)
	equal(s.user_limit(), "pcs", "no PC serves")


func test_the_fee_is_a_cost_of_each_hour() -> void:
	var s: GameState = _game()
	for i: int in 7 * DAY:
		s.step_hour()
	near(s.cash, GameState.START_CASH - 0.1 * 7 * DAY, 1e-6, "72 dollars in 720 hours")
	near(s.ledger.day_total(3, "internet"), -2.4, 1e-9, "the ledger")
	near(s.daily_profit(), -2.4, 1e-9, "the profit of a day")
	near(s.net_per_second(), -0.1 * SimClock.HOURS_PER_SECOND, 1e-9, "the profit of now")


## The cash is zero when the fee comes. The game warns one time, and it goes on.
func test_a_fee_with_no_cash() -> void:
	var s: GameState = _game()
	var events: Array[Dictionary] = _listen(s)
	s.cash = 0.0
	for i: int in 3 * DAY:
		s.step_hour()
	near(s.cash, -7.2, 1e-6, "a debt")
	equal(events.map(func(e: Dictionary) -> String: return e["type"]), ["cash_negative", "rescue_start"], "one warning")
	equal(s.line_problem("small"), "You already have the line of Test small.", "the present line")
	check(s.line_problem("middle").contains("50"), "no money for the installation")


func test_a_new_plan_works_on_the_next_morning() -> void:
	var s: GameState = _game()
	var events: Array[Dictionary] = _listen(s)
	for i: int in 9:
		s.step_hour()
	equal(s.order_line("middle"), "", "order")
	near(s.ledger.day_total(0, "internet"), -0.9 - 50.0, 1e-9, "the installation costs money now")
	equal([s.internet.plan_id, s.internet.ordered_id], ["small", "middle"], "the old line works until then")
	check(not s.order_line("large").is_empty(), "one change at a time")
	while s.hour < 32:
		equal(s.line_users(), 10.0, "hour %d" % s.hour)
		s.step_hour()
	equal([s.internet.plan_id, s.internet.ordered_id, s.line_users()], ["middle", "", 20.0], "08:00")
	equal(events, [{"type": "line_changed", "provider": "Test middle", "users": 20, "hour": 32}] as Array[Dictionary], "the event")
	var before: float = s.cash
	s.step_hour()
	near(before - s.cash, 0.2, 1e-9, "the new fee")
	equal(s.line_problem("cable"), "There is no internet plan with the id cable.", "an unknown plan")


func test_the_second_line_carries_the_users_in_an_outage() -> void:
	var s: GameState = _serving(1)
	equal(s.end_second_line(), "You have no second line.", "nothing to end")
	equal(s.order_second_line(), "", "order")
	check(not s.order_second_line().is_empty(), "it is on its way")
	while s.hour < 8:
		s.step_hour()
	check(s.internet.has_second, "it works")
	near(s.internet.fee_per_hour(), 0.15, 1e-9, "two fees")
	equal(s.line_users(), 10.0, "it adds no users while the first line works")
	var events: Array[Dictionary] = _listen(s)
	_run_to_outage(s)
	equal(s.line_users(), 15.0, "the second line")
	equal(events[-1]["type"], "line_second", "the event")
	equal(s.end_second_line(), "", "end it")
	check(s.internet.has_second, "it works until the morning")
	for i: int in DAY:
		s.step_hour()
	check(not s.internet.has_second, "it is gone")


func test_no_user_reaches_the_model_in_an_outage() -> void:
	var s: GameState = _serving(2)
	s.stop(s.machines[1].id)
	equal(s.rent_out(s.machines[1].id), "", "rent out")
	for i: int in 25 * DAY:
		s.step_hour()
	var events: Array[Dictionary] = _listen(s)
	_run_to_outage(s)
	var users: float = s.users
	check(s.hour >= Internet.QUIET_DAYS * DAY, "not in the first 30 days")
	equal([s.line_users(), s.user_limit(), s.paying_users()], [0.0, "line", 0.0], "the line is out")
	equal(events[-1]["type"], "line_out", "the event")
	equal(events[-1]["provider"], "Test small", "the provider")
	equal(s.mailbox.mails()[-1]["key"], "line_out", "the mail")
	var cash: float = s.cash
	s.step_hour()
	near(s.cash - cash, s.rent_per_hour() - s.cost_per_hour - 0.1, 1e-9, "the rental pays, the users do not")
	check(s.rent_per_hour() > 0.0, "a rental")
	check(s.users < users and s.users > users * 0.9, "a few users go away")
	s.step_hour()
	check(s.internet.is_out(), "the last hour")
	s.step_hour()
	check(not s.internet.is_out(), "three hours")
	equal(events[-1]["type"], "line_back", "the event at the end")


func test_an_outage_does_not_stop_a_repair() -> void:
	var s: GameState = _serving(1)
	_run_to_outage(s)
	s.repair_book = RepairBook.from_text(JSON.stringify([{
		"id": "a", "parts": PcBuild.SLOTS, "dead": [], "open": ["memory"],
		"min_tflops": 1.0, "min_vram_gb": 1, "pay": 99.0,
	}]))
	equal(s.take_repair(), "", "take it")
	equal(s.finish_repair(s.repair.build(s.catalog)), "", "finish it")


## The outages come only from the seed and from the plan.
func test_the_same_seed_gives_the_same_outages() -> void:
	var first: Array[Vector2i] = _outages(SEED, 200)
	equal(_outages(SEED, 200), first, "the same seed")
	check(_outages(SEED + 1, 200) != first, "a different seed")
	equal(first.size(), 17, "one in each 10 days, and none in the first 30 days")
	for each: Vector2i in first:
		equal(each.y - each.x, 3, "the length")


## The commands of the player and the number generator of the game do not move an outage.
func test_a_busy_player_gets_the_same_outages() -> void:
	var s: GameState = _serving(1)
	var hours: Array[int] = []
	for i: int in 200 * DAY:
		if i % 97 == 0:
			s.rng.randi()
			s.buy("gpu")
		s.step_hour()
		if s.internet.is_out() and (hours.is_empty() or s.hour > hours[-1] + 3):
			hours.append(s.hour)
	equal(hours, _outages(SEED, 200).map(func(v: Vector2i) -> int: return v.x), "the hours")


## The breaker trips, the line fails, the bill comes, and a new plan starts together.
func test_an_outage_at_the_hour_of_other_events() -> void:
	var s: GameState = _serving(1)
	_run_to_outage(s)
	equal(s.order_line("middle"), "", "order in an outage")
	s.breaker_on = false
	s.machines[0].is_on = false
	equal(s.user_limit(), "line", "the first reason")
	# The change comes at 08:00, at the end of the outage.
	s.hour = 1239 * DAY + 7
	s._story = GameState.STORY_DAYS.size()
	s.internet.out_until = s.hour + 1
	s.mailbox = Mailbox.create(1)
	var events: Array[Dictionary] = _listen(s)
	s.step_hour()
	equal(events.map(func(e: Dictionary) -> String: return e["type"]), ["line_changed"], "one event")
	equal([s.line_users(), s.internet.is_out()], [20.0, false], "the new line works")
	equal(s.reset_breaker(), "", "the breaker")
	near(s.capacity(), 96.0, 1e-6, "the PC serves again")
	var again: GameState = _load(s)
	equal(again.to_dict() if again else {}, s.to_dict(), "it loads")


## Midnight before the first day of a month has the bill, and here also an outage and a trip.
func test_an_outage_with_a_bill_and_a_trip() -> void:
	var s: GameState = _serving(1)
	s.hour = 31 * DAY - 1
	s.machines[0].load_watts = 9000.0
	s.machines[0].supply_watts = 9999.0
	s.internet.plans = LineCatalog.from_text(JSON.stringify([
		TestLines.line("small", {"outage_days": 1, "outage_low": 23, "outage_high": 23}), TestLines.second()]))
	var events: Array[Dictionary] = _listen(s)
	for i: int in 2:
		s.step_hour()
	var types: Array = events.map(func(e: Dictionary) -> String: return e["type"])
	types.sort()
	equal(types, ["breaker_tripped", "line_out"], "both events")
	var keys: Array = s.mailbox.mails().map(func(m: Dictionary) -> String: return m["key"])
	for key: String in ["power_bill", "breaker", "line_out"]:
		equal(keys.count(key), 1, key)


func test_the_router_has_two_free_ports() -> void:
	var s: GameState = _serving(2)
	_add(s)
	var third: int = s.machines[2].id
	equal([s.ports(), s.ports_used()], [2, 2], "all ports are in use")
	check(s.serve_problem(third).contains("no free port"), s.serve_problem(third))
	check(not s.serve(third).is_empty(), "it does not serve")
	equal(s.rent_out(third), "", "a rental needs no port of its own")
	s.stop(third)
	equal(s.buy_item("switch"), "", "buy the switch")
	equal(s.ports(), 10, "more ports")
	for i: int in 5:
		_add(s)
	for machine: Machine in s.machines:
		if machine.job == Machine.Job.IDLE:
			equal(s.serve(machine.id), "", machine.name)
	equal(s.ports_used(), 8, "eight PCs serve")
	equal(s.equipment_preview("")["ports"], 10, "the preview")


func test_the_line_is_in_the_save_data() -> void:
	var s: GameState = _serving(1)
	s.order_second_line()
	_run_to_outage(s)
	s.order_line("large")
	var again: GameState = _load(s)
	equal(again.to_dict() if again else {}, s.to_dict(), "all values")
	if again == null:
		return
	TestParts.no_events(again)
	for i: int in 40 * DAY:
		s.step_hour()
		again.step_hour()
	equal(again.to_dict(), s.to_dict(), "the same future")
	for bad: Array in [["plan", 3], ["has_second", 1], ["out_until", -1], ["since", s.hour + 1],
			["ordered", null], ["changes_second", "x"], ["out_until", s.hour + 25]]:
		var d: Dictionary = s.to_dict()
		d["internet"][bad[0]] = bad[1]
		equal(GameState.from_dict(d, s.catalog, s.item_catalog, TestLines.three()), null, "%s" % [bad])


## A plan that the game does not have any more becomes the smallest one that is large enough.
func test_a_lost_plan_becomes_a_different_one() -> void:
	var s: GameState = _serving(1)
	s.internet.plan_id = "large"
	s.users = 40.0
	var d: Dictionary = s.to_dict()
	d["internet"]["plan"] = "gone"
	d["internet"]["ordered"] = "gone_too"
	var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, TestLines.three())
	equal([again.internet.plan_id, again.internet.ordered_id] if again else [], ["large", ""], "the line")


## A save from the days when the router had more ports.
func test_a_save_with_too_many_servers_gets_the_switch() -> void:
	var s: GameState = _serving(2)
	for i: int in 2:
		_add(s)
		s.machines[-1].job = Machine.Job.SERVE
	var cash: float = s.cash
	var again: GameState = _load(s)
	if again == null:
		check(false, "it loads")
		return
	equal([again.ports_used(), again.ports(), again.cash], [4, 10, cash], "all PCs serve, and the switch is free")
	check(again.load_notice.contains("Switch"), again.load_notice)
	for i: int in 48:
		again.step_hour()
	equal(again.ports_used(), 4, "they go on")
	equal(_load(again).load_notice, "", "one gift only")
	equal(_load(_serving(2)).ports(), 2, "a save with enough ports gets nothing")


## Eight PCs serve 40 users in a save from before the internet.
func test_an_old_save_keeps_its_users() -> void:
	var s: GameState = _serving(2)
	s.buy_item("switch")
	for i: int in 6:
		_add(s)
		equal(s.serve(s.machines[-1].id), "", "serve")
	s.items.clear()
	s.users = 40.0
	var old: GameState = _load_old(s)
	if old == null:
		check(false, "it loads")
		return
	equal([old.internet.plan_id, old.ports()], ["large", 10], "the line and the switch")
	near(old.paying_users(), 40.0, 1e-6, "all users stay")
	near(old.cash, s.cash, 1e-9, "a gift costs nothing")
	equal(_line_mails(old), ["line_gift_switch"], "one mail")
	equal(old.goals_done.count("fast_line"), 1, "the goal is done")
	for i: int in Internet.QUIET_DAYS * DAY - 1:
		old.step_hour()
		if old.internet.is_out():
			check(false, "an outage after %d hours" % i)
			return
	check(old.paying_users() >= 40.0, "no user goes away in 30 days")


func test_an_old_save_with_few_users_gets_the_basic_line() -> void:
	var s: GameState = _serving(1)
	s.price = 1000.0
	var old: GameState = _load_old(s)
	equal([old.internet.plan_id, old.items, _line_mails(old)] if old else [],
			["small", [] as Array[String], ["line_start"]], "the basic line and one mail")
	check(not old.goals_done.has("fast_line"), "the goal is open")


func test_the_goal_of_the_better_line() -> void:
	var s: GameState = _game()
	equal(Goals.progress("fast_line", s), Vector2(0, 1), "the basic line")
	s.order_line("middle")
	equal(Goals.progress("fast_line", s), Vector2(0, 1), "not before it works")
	while s.hour < 8:
		s.step_hour()
	equal(s.goals_done, ["fast_line"] as Array[String], "it works")


# ---------------------------------------------------------------- the games

func _listen(s: GameState) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	s.happened.connect(func(event: Dictionary) -> void:
		if not event["type"] in ["goal_done", "record"]:
			events.append(event))
	return events


func _line_mails(s: GameState) -> Array:
	return s.mailbox.mails().map(func(m: Dictionary) -> String: return m["key"]).filter(
			func(key: String) -> bool: return key.begins_with("line_"))


func _run_to_outage(s: GameState) -> void:
	for i: int in 60 * DAY:
		if s.internet.is_out():
			return
		s.step_hour()
	check(false, "no outage in 60 days")


## The first hour of each outage, and the first hour after it.
func _outages(seed_value: int, days: int) -> Array[Vector2i]:
	var s: GameState = TestParts.no_events(GameState.create(_catalog(), seed_value, _items(), TestLines.three()))
	var found: Array[Vector2i] = []
	for i: int in days * DAY:
		s.step_hour()
		if s.internet.is_out() and (found.is_empty() or found[-1].x + 3 <= s.hour):
			found.append(Vector2i(s.hour, s.internet.out_until))
	return found


func _load(s: GameState) -> GameState:
	return GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)


## As `SaveStore` reads a file from before the internet.
func _load_old(s: GameState) -> GameState:
	var d: Dictionary = s.to_dict()
	d["internet"] = {}
	return GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)


func _game() -> GameState:
	return TestParts.no_events(GameState.create(_catalog(), SEED, _items(), TestLines.three()))


func _items() -> ItemCatalog:
	return ItemCatalog.from_text('[{"id":"switch","kind":"garage","name":"Switch","price":60,"ports":8}]')


func _catalog() -> Catalog:
	var c: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		c.add(TestParts.make(type, {"launch": "2019-01-01", "price": 1}))
	return c


func _add(s: GameState) -> void:
	var b: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		s.inventory.append(type)
		b.place(s.catalog.find(type))
	equal(s.assemble(b, "Rig %d" % (s.machines.size() + 1)), "", "assemble")


## A game in which this many PCs serve a model that 40 people want.
func _serving(count: int) -> GameState:
	var s: GameState = _game()
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Parrot"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 10.0
	s.models.append(model)
	s.release(model.id)
	s.set_price(s.fair_price())
	for i: int in count:
		_add(s)
		equal(s.serve(s.machines[i].id), "", "serve")
	return s
