extends TestCase
## The goals of the garage.


func test_a_new_game_starts_with_the_first_goal() -> void:
	var s: GameState = _state(0)
	equal(s.goal(), "second_pc", "the goal")
	equal(s.goals_done, [] as Array[String], "nothing is done")
	for id: String in Goals.LIST:
		check(not Goals.is_done(id, s), id)
		check(Goals.progress(id, s).y >= 1.0, "%s needs something" % id)
	equal(Goals.progress("toaster", s), Vector2(0, 1), "an unknown goal")


func test_the_number_of_pcs() -> void:
	equal(Goals.progress("second_pc", _state(1)), Vector2(1, 2), "one PC")
	_expect("second_pc", _state(1), _state(2))
	_expect("full_shelf", _state(7), _state(8))


func test_repairs() -> void:
	var s: GameState = _state(1)
	s.repairs_done = 2
	var done: GameState = _state(1)
	done.repairs_done = 3
	_expect("repairs_3", s, done)


## The screens show 20 for a quality of 19.6.
func test_quality() -> void:
	_expect("quality_20", _with_model(19.4), _with_model(19.6))
	_expect("quality_50", _with_model(49.4), _with_model(50.0))


func test_the_second_circuit() -> void:
	var s: GameState = _state(1)
	s.buy_item("fan")
	var done: GameState = _state(1)
	equal(done.buy_item("circuit"), "", "buy")
	_expect("circuit", s, done)


func test_four_cool_pcs() -> void:
	_expect("cool_4", _busy(3), _busy(4))
	var s: GameState = _busy(5)
	s.stop(s.machines[0].id)
	check(Goals.is_done("cool_4", s), "four of five work")
	s.stop(s.machines[1].id)
	check(not Goals.is_done("cool_4", s), "three of five work")
	var hot: GameState = _busy(5)
	hot.machines[4].load_watts = 900.0
	equal(Goals.progress("cool_4", hot), Vector2(3, 4), "four are cool, but one is hot")


func test_the_profit_of_each_day() -> void:
	for amount: float in [20.0, 50.0, 200.0]:
		_expect("day_%d" % roundi(amount), _with_profit(amount - 0.1), _with_profit(amount + 0.1))


## The mean of the last seven full days: users and rental, minus electricity.
func test_the_daily_profit() -> void:
	var s: GameState = _state(0)
	s.hour = 10 * 24 + 5
	s.ledger.add(2, "income", 7000.0)
	s.ledger.add(3, "income", 70.0)
	s.ledger.add(4, "rent", 35.0)
	s.ledger.add(5, "repairs", 70.0)
	s.ledger.add(6, "parts", -500.0)
	s.ledger.add(7, "sales", 300.0)
	s.ledger.add(8, "items", -40.0)
	s.ledger.add(9, "electricity", -14.0)
	s.ledger.add(10, "income", 9000.0)
	near(s.daily_profit(), 13.0, 1e-9, "the profit")
	near(_state(0).daily_profit(), 0.0, 1e-9, "the first day")


func test_a_goal_comes_one_time_with_an_event_and_a_mail() -> void:
	var s: GameState = _state(1)
	var events: Array[Dictionary] = []
	s.happened.connect(func(event: Dictionary) -> void: events.append(event))
	_add(s)
	equal(events, [{"type": "goal_done", "goal": "second_pc", "hour": 0}] as Array[Dictionary],
			"the event")
	equal(_goal_mails(s), ["goal_second_pc"] as Array[String], "the mail")
	equal([s.goals_done, s.goal()], [["second_pc"] as Array[String], "repairs_3"], "the next goal")
	equal(s.sell_machine(s.machines[1].id), "", "sell")
	check(not Goals.is_done("second_pc", s), "one PC again")
	equal(s.goals_done, ["second_pc"] as Array[String], "a goal stays done")
	_add(s)
	equal(events.size(), 1, "no second event")


## A goal that needs only time comes at midnight.
func test_the_check_of_each_day() -> void:
	var s: GameState = _with_profit(25.0)
	s.step_hour()
	equal(s.goals_done, [] as Array[String], "01:00")
	while s.hour % 24 != 0:
		s.step_hour()
	equal(s.goals_done, ["day_20"] as Array[String], "midnight")
	equal(s.goal(), "second_pc", "a later goal can be done first")


func test_all_goals_done_give_an_empty_text() -> void:
	var s: GameState = _state(0)
	s.goals_done = Goals.LIST.duplicate()
	equal(s.goal(), "", "no goal")


func test_goals_are_in_the_save_data() -> void:
	var s: GameState = _state(2)
	equal(s.goals_done, ["second_pc"] as Array[String], "one goal")
	s.sell_machine(s.machines[1].id)
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	equal(again.to_dict() if again else {}, s.to_dict(), "all values")
	for bad: Variant in ["second_pc", ["toaster"], ["circuit", "circuit"], [7]]:
		var d: Dictionary = s.to_dict()
		d["goals_done"] = bad
		equal(GameState.from_dict(d, s.catalog, s.item_catalog), null, "%s" % [bad])


## Such a save has no goals. The player must not get many mails at one time.
func test_an_old_save_with_eight_pcs_gets_no_mail() -> void:
	var s: GameState = _state(8)
	var d: Dictionary = s.to_dict()
	d.erase("goals_done")
	d["mailbox"] = Mailbox.create(1).to_dict()
	var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog)
	equal(again.goals_done, ["second_pc", "full_shelf"] as Array[String], "the goals")
	var events: Array[Dictionary] = []
	again.happened.connect(func(event: Dictionary) -> void:
		if event["type"] != "record":
			events.append(event))
	for i: int in 48:
		again.step_hour()
	equal(events, [] as Array[Dictionary], "no event")
	equal(_goal_mails(again), [] as Array[String], "no mail")


func _expect(id: String, before: GameState, after: GameState) -> void:
	check(not Goals.is_done(id, before), "%s: %s is not enough" % [id, Goals.progress(id, before)])
	check(Goals.is_done(id, after), "%s: %s is enough" % [id, Goals.progress(id, after)])


func _goal_mails(s: GameState) -> Array[String]:
	var keys: Array[String] = []
	for mail: Dictionary in s.mailbox.mails():
		if mail["key"].begins_with("goal_"):
			keys.append(mail["key"])
	return keys


## This profit on each of the last seven full days, and no command after it.
func _with_profit(amount: float) -> GameState:
	var s: GameState = _state(0)
	s.hour = 20 * 24
	for day: int in range(13, 21):
		s.ledger.add(day, "income", amount)
	return s


func _with_model(quality: float) -> GameState:
	var s: GameState = _state(0)
	var model: AiModel = AiModel.new()
	model.quality = quality
	s.models.append(model)
	return s


func _busy(count: int) -> GameState:
	var s: GameState = _state(count)
	for machine: Machine in s.machines:
		equal(s.rent_out(machine.id), "", "rent out")
	return s


func _state(pcs: int) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type, {"launch": "2019-01-01"}))
	var s: GameState = GameState.create(parts, 1, ItemCatalog.from_text(
			'[{"id":"fan","kind":"garage","name":"Fan","price":1,"room_cut":0.1},'
			+ '{"id":"circuit","kind":"garage","name":"Circuit","price":1,"limit_w":3680}]'))
	for i: int in pcs:
		_add(s)
	return s


func _add(s: GameState) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		s.inventory.append(type)
		build.place(s.catalog.find(type))
	equal(s.assemble(build, "Rig"), "", "assemble")
