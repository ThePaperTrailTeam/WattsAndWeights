extends TestCase
## The server plans of the hall, and the copies that the player orders from them.

## The hour of the first order: 10:00 on the first day of the test.
const ORDER_HOUR: int = 40 * 24 + 10
## All parts of the server of `_ids`. Each default part costs $100.
const PARTS_PRICE: float = 800.0

var _events: Array[Dictionary] = []


func test_a_plan_needs_a_hall() -> void:
	var s: GameState = _state()
	s.open_office()
	equal(s.save_plan(_build(s), "Bertha"), "You do not have a hall.", "no hall")
	s.open_hall()
	equal(s.save_plan(_build(s), "  Bertha "), "", "with a hall")
	equal([s.plan_book.plans.size(), s.plan_book.plans[0].name], [1, "Bertha"], "the plan")


func test_a_change_of_the_server_does_not_change_the_plan() -> void:
	var s: GameState = _hall(1)
	var machine: Machine = _add(s)
	s.save_plan(machine.build, "Bertha")
	var before: Array[String] = s.plan_book.plans[0].part_ids.duplicate()
	equal(s.copies_of(s.plan_book.plans[0]), [machine], "the first server is one of the plan")
	machine.build.remove("gpu", 0)
	machine.build.place(s.catalog.find("gpu_big"))
	equal(s.plan_book.plans[0].part_ids, before, "the plan is the same")
	equal(s.copies_of(s.plan_book.plans[0]), [], "the changed server is not one of the plan")


func test_a_plan_says_why_it_cannot_be_saved() -> void:
	var s: GameState = _hall(1)
	check(not s.save_plan(PcBuild.new(), "Bertha").is_empty(), "no parts")
	check(s.save_plan(_build(s, "case"), "Bertha").contains("server case"), "a PC of the garage")
	check(s.save_plan(_build(s), "   ").contains("name"), "no name")
	equal(s.save_plan(_build(s), "Bertha"), "", "a plan")
	check(s.save_plan(_build(s), "Second").contains("Bertha has the same parts"), "the same parts")
	check(s.save_plan(_build(s, "case_rack", "gpu_big"), "bertha").contains("already"), "the same name")
	equal(s.plan_book.plans.size(), 1, "a refused command changes nothing")


func test_the_book_holds_eight_plans() -> void:
	var s: GameState = _hall(1)
	for i: int in PlanBook.MAX_PLANS + 1:
		s.catalog.add(TestParts.make("gpu", {"id": "gpu_%d" % i}))
	for i: int in PlanBook.MAX_PLANS:
		equal(s.save_plan(_build(s, "case_rack", "gpu_%d" % i), "Plan %d" % i), "", "plan %d" % i)
	var more: PcBuild = _build(s, "case_rack", "gpu_%d" % PlanBook.MAX_PLANS)
	check(s.save_plan(more, "More").contains("8 plans"), "full")
	equal(s.delete_plan(s.plan_book.plans[0].id), "", "a delete")
	equal(s.save_plan(more, "More"), "", "one place is free")


func test_a_plan_gets_a_new_name() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	s.save_plan(_build(s, "case_rack", "gpu_big"), "Other")
	equal(s.rename_plan(id, "A name that is much too long"), "", "a long name")
	equal(s.plan_book.find(id).name, "A name that is m", "it is cut")
	equal(s.rename_plan(id, "a NAME that is m"), "", "its own name is not a problem")
	check(s.rename_plan(id, "other").contains("already"), "the name of a different plan")
	check(not s.rename_plan(id, "").is_empty(), "no name")
	check(not s.rename_plan(999, "X").is_empty() and not s.delete_plan(999).is_empty(), "no such plan")


func test_a_free_name_gets_a_number() -> void:
	var s: GameState = _hall(1)
	equal([s.plan_book.free_name("Bertha"), s.plan_book.free_name(" ")], ["Bertha", "Plan"], "free")
	_plan(s)
	equal(s.plan_book.free_name("Bertha"), "Bertha 2", "the next one")
	s.save_plan(_build(s, "case_rack", "gpu_big"), "A server so long")
	equal(s.plan_book.free_name("A server so long as this"), "A server so l 2", "it fits the tape")


func test_copies_come_on_the_second_morning() -> void:
	var s: GameState = _hall(2)
	var id: int = _plan(s)
	var cash: float = s.cash
	equal(s.order_copies(id, 5), "", "an order")
	equal(cash - s.cash, 5.0 * (PARTS_PRICE + PlanBook.BUILD_FEE), "the money leaves now")
	equal(s.plan_book.orders[0].hour, 42 * 24 + 8, "two days later, at 08:00")
	equal([s.machines.size(), s.plan_book.waiting()], [0, 5], "nothing stands there")
	_go_to(s, 42 * 24 + 7)
	equal(s.machines.size(), 0, "not at 07:00")
	s.step_hour()
	equal([s.machines.size(), s.plan_book.orders.size()], [5, 0], "all are there")
	for i: int in 5:
		var machine: Machine = s.machines[i]
		equal([machine.name, machine.site_id, machine.rack, machine.slot],
				["Bertha %d" % (i + 1), Site.HALL, i / 4 + 1, i % 4 + 1], "copy %d" % i)
		check(machine.is_on and machine.job == Machine.Job.IDLE and machine.build.can_start(), "it is on and free")
	var events: Array[Dictionary] = _events.filter(func(e: Dictionary) -> bool: return e["type"] == "copies_here")
	equal(events.size(), 1, "one event")
	equal([events[0]["name"], events[0]["count"], events[0]["machine_ids"].size()], ["Bertha", 5, 5], "its values")
	equal(s.order_copies(id, 1), "", "one more")
	_go_to(s, 44 * 24 + 8)
	equal(s.machines[5].name, "Bertha 6", "the numbers go on")


func test_the_parts_of_the_inventory_stay() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	_give_parts(s)
	var before: Array[String] = s.inventory.duplicate()
	s.order_copies(id, 1)
	_go_to(s, 42 * 24 + 8)
	equal(s.inventory, before, "the inventory")


func test_an_order_says_why_it_cannot_go() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	check(not s.order_copies(999, 1).is_empty(), "no plan")
	check(not s.order_copies(id, 0).is_empty() and not s.order_copies(id, -4).is_empty(), "no copy")
	check(s.order_copies(id, 5).contains("4 free places"), "too few places: " + s.order_copies(id, 5))
	s.cash = 2.0 * (PARTS_PRICE + PlanBook.BUILD_FEE) - 1.0
	check(s.order_copies(id, 2).contains("$"), "too little money: " + s.order_copies(id, 2))
	equal([s.plan_book.orders.size(), s.plan_book.plans[0].ordered], [0, 0], "a refused order changes nothing")
	equal(s.order_copies(id, 1), "", "one copy")
	s.cash = 1000000.0
	s.catalog.add(TestParts.make("gpu", {"id": "gpu_late", "name": "Late card", "launch": "2090-01-31"}))
	s.save_plan(_build(s, "case_rack", "gpu_late"), "Late")
	check(s.order_copies(s.plan_book.plans[1].id, 1).contains("Late card goes on sale"), "a part of the future")


func test_an_order_holds_its_places() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	_add(s)
	s.order_copies(id, 2)
	equal(s.free_place(Site.HALL), Vector2i(1, 4), "the first free place")
	_add(s)
	equal([s.machines[1].rack, s.machines[1].slot], [1, 4], "a PC does not take a held place")
	check(s.full_racks_problem(Site.HALL).contains("your order holds 2"), "full: " + s.full_racks_problem(Site.HALL))
	_give_parts(s)
	check(not s.assemble(_build(s), "PC", Site.HALL).is_empty(), "no place for one more")
	check(not s.order_copies(id, 1).is_empty(), "and for no copy")
	_go_to(s, 42 * 24 + 8)
	equal(s.machines.size(), 4, "all stand there")
	equal([s.machines[2].slot, s.machines[3].slot], [2, 3], "at their places")


## Between the order and the delivery the player buys a rack, deletes the plan, and loses the money.
func test_an_order_does_not_change_after_it_is_paid() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	s.order_copies(id, 3)
	equal(s.buy_rack(Site.HALL), "", "one more rack")
	s.rename_plan(id, "Gertrud")
	s.delete_plan(id)
	s.cash = -500.0
	_go_to(s, 42 * 24 + 8)
	equal(s.machines.size(), 3, "the copies come")
	equal([s.machines[0].name, s.machines[2].rack, s.machines[2].slot], ["Bertha 1", 1, 3], "as they were ordered")


func test_two_orders_come_on_their_own_days() -> void:
	var s: GameState = _hall(2)
	var id: int = _plan(s)
	s.order_copies(id, 1)
	_go_to(s, ORDER_HOUR + 24)
	s.order_copies(id, 2)
	_go_to(s, 42 * 24 + 8)
	equal(s.machines.size(), 1, "the first order")
	_go_to(s, 43 * 24 + 8)
	equal(s.machines.map(func(m: Machine) -> String: return m.name), ["Bertha 1", "Bertha 2", "Bertha 3"], "all")


func test_copies_are_off_while_the_breaker_is_open() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	s.order_copies(id, 1)
	_go_to(s, 42 * 24 + 7)
	s.find_site(Site.HALL).racks[0].breaker_on = false
	s.step_hour()
	check(not s.machines[0].is_on, "no power in the rack")


func test_all_copies_serve_and_stop_with_one_command() -> void:
	var s: GameState = _hall(2)
	var id: int = _plan(s)
	check(s.serve_copies(id).contains("free"), "no copy: " + s.serve_copies(id))
	s.order_copies(id, 6)
	_go_to(s, 42 * 24 + 8)
	check(not s.serve_copies(id).is_empty(), "no model")
	_model(s)
	s.rent_out(s.machines[0].id)
	s.machines[1].dead_part = "gpu"
	equal(s.serve_copies(id), "", "serve")
	equal(_jobs(s), [Machine.Job.RENT, Machine.Job.IDLE, Machine.Job.SERVE, Machine.Job.SERVE, Machine.Job.SERVE,
			Machine.Job.SERVE], "each free copy that is in good order")
	equal(s.stop_copies(id), "", "stop")
	equal(_jobs(s).count(Machine.Job.SERVE), 0, "none serves")
	equal(s.machines[0].job, Machine.Job.RENT, "the rental goes on")
	check(not s.stop_copies(id).is_empty(), "nothing to stop")


func test_the_facts_of_a_plan_are_those_of_a_real_copy() -> void:
	var s: GameState = _hall(1)
	_plan(s)
	var plan: ServerPlan = s.plan_book.plans[0]
	_model(s)
	s.price = 24.0
	var facts: PlanFacts = PlanFacts.of(s, plan)
	equal(facts.price, PARTS_PRICE + PlanBook.BUILD_FEE, "the price")
	equal(facts.weak_points, [], "no weak point")
	var machine: Machine = _add(s)
	equal([facts.watts, facts.memory_gb, facts.work_tflops], [machine.load_watts, machine.memory_gb, machine.work_tflops()], "the server")
	s.rent_out(machine.id)
	near(facts.rent_day, 24.0 * (s.rent_per_hour() - s.cost_per_hour / s.power_factor()), 0.0001, "a day of rental")
	s.stop(machine.id)
	s.serve(machine.id)
	near(facts.serve_users, s.capacity(), 0.0001, "the users")
	near(facts.serve_day, 24.0 * (Market.income(s.capacity(), 24.0) - s.cost_per_hour / s.power_factor()), 0.0001, "a day of users")


func test_the_facts_count_the_requests_with_no_answer() -> void:
	var s: GameState = _hall(1)
	_plan(s)
	var plan: ServerPlan = s.plan_book.plans[0]
	_model(s)
	check(PlanFacts.of(s, plan).api_note.contains("closed"), "a closed API")
	s.serve(_add(s).id)
	equal(s.open_api(), "", "open")
	s.api.reach = 1000.0
	var facts: PlanFacts = PlanFacts.of(s, plan)
	var before: float = s.api_money_per_day() - 24.0 * s.cost_per_hour / s.power_factor()
	s.serve(_add(s).id)
	near(facts.api_day, s.api_money_per_day() - 24.0 * s.cost_per_hour / s.power_factor() - before, 0.0001, "the same as a real copy")
	s.api.reach = 10.0
	check(PlanFacts.of(s, plan).api_note.contains("Each request"), "nothing to answer")


func test_the_users_of_a_plan_do_not_change_with_the_hour() -> void:
	var s: GameState = _hall(1)
	_plan(s)
	_model(s)
	s.serve(_add(s).id)
	s.open_api()
	var seen: Array[float] = []
	for hour: int in [2, ApiDesk.NOON]:
		s.hour = ORDER_HOUR / 24 * 24 + hour
		seen.append(PlanFacts.of(s, s.plan_book.plans[0]).serve_users)
	near(seen[0], seen[1], 1e-6, "night and noon")


func test_there_is_no_income_without_a_good_base() -> void:
	var s: GameState = _hall(1)
	_plan(s)
	var plan: ServerPlan = s.plan_book.plans[0]
	var facts: PlanFacts = PlanFacts.of(s, plan)
	check(facts.serve_note.contains("No model") and facts.serve_day == 0.0, "no model: " + facts.serve_note)
	_model(s)
	s.live_model().params_b = 40.0
	facts = PlanFacts.of(s, plan)
	check(not facts.serve_note.is_empty() and facts.serve_users == 0.0, "too large: " + facts.serve_note)
	s.live_model().params_b = 0.1
	s.price = 1000000.0
	facts = PlanFacts.of(s, plan)
	check(facts.serve_note.contains("each user"), "nobody wants it: " + facts.serve_note)


func test_a_plan_tells_its_weak_points() -> void:
	var s: GameState = _hall(1)
	s.catalog.add(TestParts.make("gpu", {"id": "gpu_hungry", "watts": 900, "tflops": 500.0, "vram_gb": 48}))
	s.save_plan(_build(s, "case_rack", "gpu_hungry"), "Hungry")
	var facts: PlanFacts = PlanFacts.of(s, s.plan_book.plans[0])
	var text: String = " ".join(facts.weak_points)
	for word: String in ["power supply", "processor", "PC memory"]:
		check(text.contains(word), "%s: %s" % [word, text])
	equal([facts.rent_day, facts.serve_day], [0.0, 0.0], "it earns nothing")
	check(facts.serve_note.contains("turns off"), "and says why")


func test_the_outlook_counts_all_that_stands_and_comes() -> void:
	var s: GameState = _hall(2)
	s.catalog.add(TestParts.make("psu", {"id": "psu_big", "capacity_w": 3000}))
	s.catalog.add(TestParts.make("gpu", {"id": "gpu_hot", "watts": 2000}))
	var build: PcBuild = _build(s, "case_rack", "gpu_hot", "psu_big")
	s.save_plan(build, "Hot")
	var plan: ServerPlan = s.plan_book.plans[0]
	var each: float = build.load_watts()
	for part: Part in build.all_parts():
		s.inventory.append(part.id)
	equal(s.assemble(build, "PC", Site.HALL), "", "a server")
	s.order_copies(plan.id, 1)
	var after: PlanFacts.Outlook = PlanFacts.outlook(s, plan, 1)
	equal([after.racks, after.rack_watts], [[1], [each * 3.0]], "three in the rack")
	equal(after.warnings.filter(func(w: String) -> bool: return w.contains("breaker")), [], "it holds")
	after = PlanFacts.outlook(s, plan, 3)
	equal([after.racks, after.rack_watts], [[1, 2], [each * 4.0, each]], "a full rack, and one more")
	near(after.hall_watts, each * 5.0, 0.01, "the hall")
	equal(after.price, 3.0 * (PARTS_PRICE + PlanBook.BUILD_FEE), "the price")
	equal(after.hour, 42 * 24 + 8, "the day")
	check(" ".join(after.warnings).contains("Rack 1 trips"), "a warning: %s" % [after.warnings])
	equal(s.order_copies(plan.id, 3), "", "the order goes all the same")


func test_the_first_order_is_a_goal() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	s.is_hall_offered = true
	s.is_office_offered = true
	s.goals_done = Goals.LIST + Goals.OFFICE + (["hall", "first_server"] as Array[String])
	equal(s.goal(), "first_copies", "after the first server")
	equal(Goals.progress("first_copies", s), Vector2(0, 1), "a plan is not enough")
	s.order_copies(id, 1)
	check(s.goals_done.has("first_copies"), "the order is enough")
	equal(s.goal(), "server_rack", "the next one")


func test_a_save_keeps_plans_and_orders() -> void:
	var s: GameState = _hall(2)
	var id: int = _plan(s)
	s.order_copies(id, 3)
	var again: GameState = _read(s, s.to_dict())
	if again == null:
		check(false, "the save opens")
		return
	for key: String in ["plans", "copy_orders", "next_id", "cash"]:
		equal(JSON.stringify(again.to_dict()[key]), JSON.stringify(s.to_dict()[key]), key)
	equal(again.load_notice, "", "no notice")
	_go_to(again, 42 * 24 + 8)
	equal(again.machines.size(), 3, "the copies come after a load")


func test_a_damaged_plan_does_not_damage_the_save() -> void:
	var s: GameState = _hall(1)
	_plan(s)
	for change: Dictionary in [{"name": 4}, {"name": " "}, {"parts": "gpu"}, {"parts": ["gone"]}, {"parts": []},
			{"id": -1}, {"id": 1000000}, {"ordered": 0.5}]:
		var saved: Dictionary = s.to_dict()
		saved["plans"][0].merge(change, true)
		var again: GameState = _read(s, saved)
		check(again != null and again.plan_book.plans.is_empty(), "the plan goes: %s" % change)
		check(again != null and again.load_notice.contains("server plans"), "a notice: %s" % change)
	for value: Variant in [null, 7, "text", [3]]:
		var saved: Dictionary = s.to_dict()
		saved["plans"] = value
		saved["copy_orders"] = value
		check(_read(s, saved) != null, "a list with the wrong type: %s" % [value])


func test_an_order_that_cannot_come_gives_its_money_back() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	_add(s)
	s.order_copies(id, 2)
	var paid: float = s.plan_book.orders[0].paid
	for change: Dictionary in [{"parts": ["gone"]}, {"places": [[1, 1], [1, 2]]}, {"places": [[1, 2], [1, 2]]},
			{"places": [[1, 5]]}, {"places": [[9, 1]]}, {"hour": 1}, {"hour": 90 * 24 + 8}]:
		var saved: Dictionary = s.to_dict()
		saved["copy_orders"][0].merge(change, true)
		var again: GameState = _read(s, saved)
		check(again != null and again.plan_book.orders.is_empty(), "the order goes: %s" % change)
		equal(again.cash if again else 0.0, s.cash + paid, "the money: %s" % change)
		check(again != null and again.load_notice.contains(Money.text(paid)), "a notice: %s" % change)
	for change: Dictionary in [{"places": []}, {"places": [[1]]}, {"places": [["a", 2]]}, {"paid": -5.0}, {"name": ""}]:
		var saved: Dictionary = s.to_dict()
		saved["copy_orders"][0].merge(change, true)
		var again: GameState = _read(s, saved)
		check(again != null and again.plan_book.orders.is_empty(), "a damaged order goes: %s" % change)


# ---------------------------------------------------------------- helpers

func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.make("gpu", {"id": "gpu_big", "watts": 150}))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = ORDER_HOUR
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


## A company with a hall that has this many racks.
func _hall(racks: int) -> GameState:
	var s: GameState = _state()
	s.open_office()
	s.open_hall()
	for i: int in racks - 1:
		s.find_site(Site.HALL).racks.append(Site.Rack.new())
	return s


func _build(s: GameState, case_id: String = "case_rack", card_id: String = "gpu", supply_id: String = "psu") -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(s.catalog.find({"case": case_id, "gpu": card_id, "psu": supply_id}.get(type, type)))
	return build


func _plan(s: GameState) -> int:
	equal(s.save_plan(_build(s), "Bertha"), "", "a plan")
	return s.plan_book.plans[-1].id


func _give_parts(s: GameState) -> void:
	for part: Part in _build(s).all_parts():
		s.inventory.append(part.id)


func _add(s: GameState) -> Machine:
	_give_parts(s)
	equal(s.assemble(_build(s), "PC", Site.HALL), "", "a server")
	return s.machines[-1]


func _model(s: GameState) -> void:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Test"
	model.params_b = 0.1
	model.tokens_b = 1.0
	model.quality = 50.0
	s.models.append(model)
	s.live_model_id = model.id


func _go_to(s: GameState, hour: int) -> void:
	while s.hour < hour:
		s.step_hour()


func _jobs(s: GameState) -> Array:
	return s.machines.map(func(machine: Machine) -> Machine.Job: return machine.job)


## The state as a file gives it: JSON has only floats.
func _read(s: GameState, saved: Dictionary) -> GameState:
	return GameState.from_dict(JSON.parse_string(JSON.stringify(saved)), s.catalog, s.item_catalog, s.internet.plans)
