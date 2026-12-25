extends TestCase
## The tool that plays many games. The games have parts, items, and lines of their own.


func _parts() -> Catalog:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type, {"launch": "2019-01-31", "price": 80}))
	parts.add(TestParts.make("gpu", {
		"id": "strong", "launch": "2020-02-10", "price": 200, "watts": 280, "tflops": 20.0,
		"bandwidth_gbs": 700}))
	parts.add(TestParts.make("psu", {"id": "psu_big", "launch": "2019-01-31", "price": 120, "capacity_w": 900}))
	return parts


func _shop() -> ItemCatalog:
	return ItemCatalog.from_text(JSON.stringify([
		{"id": "garage_fan", "kind": "garage", "name": "Fan", "price": 40, "room_cut": 0.5, "watts": 50},
		{"id": "garage_circuit", "kind": "garage", "name": "Circuit", "price": 100, "limit_w": 3680},
		{"id": "garage_switch", "kind": "garage", "name": "Switch", "price": 60, "ports": 8},
	]))


func _state(pcs: int) -> GameState:
	var state: GameState = GameState.create(_parts(), 1, _shop(), TestLines.unlimited())
	for i: int in pcs:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			state.inventory.append(type)
			build.place(state.catalog.find(type))
		equal(state.assemble(build, "Rig"), "", "assemble")
	return state


func _add_model(state: GameState, quality: float, params_b: float) -> void:
	var model: AiModel = AiModel.new()
	model.id = 90
	model.name = "Model"
	model.quality = quality
	model.params_b = params_b
	model.tokens_b = 1.0
	state.models.append(model)
	equal(state.release(90), "", "release")


func test_the_sum_is_the_money_of_the_game() -> void:
	var state: GameState = _state(3)
	_add_model(state, 40.0, 0.3)
	var sum: GarageSum = GarageSum.of(state)
	var net: float = sum.net()
	equal(sum.jobs.count(Machine.Job.SERVE), 1, "one PC holds all users")
	for i: int in 3:
		equal(state.serve(state.machines[i].id) if sum.jobs[i] == Machine.Job.SERVE
				else state.rent_out(state.machines[i].id), "", "job")
	equal(state.set_price(sum.price), "", "price")
	for hour: int in 24 * 200:
		state.step_hour()
	near(state.daily_profit(), net, 0.05, "dollars each day")
	near(state.users, sum.users, 0.05, "users")


func test_a_hot_garage_makes_less_money() -> void:
	var cool: GarageSum = GarageSum.of(_state(4))
	var hot: GarageSum = cool.copy()
	for i: int in 4:
		hot.watts[i] = 500.0
		cool.watts[i] = 500.0
	cool.equipment = GarageSum.equipment_of(["garage_fan"], _shop())
	check(cool.net() > hot.net(), "the fan brings money")


func test_too_many_watts_trip_the_breaker() -> void:
	var sum: GarageSum = GarageSum.of(_state(2))
	sum.watts[0] = RoomPower.LIMIT_W
	equal(sum.net(), GarageSum.TRIPS, "one circuit")
	sum.equipment = GarageSum.equipment_of(["garage_circuit"], _shop())
	check(sum.net() > GarageSum.TRIPS, "two circuits")


func test_a_change_of_the_copy_does_not_change_the_sum() -> void:
	var sum: GarageSum = GarageSum.of(_state(1))
	var before: float = sum.net()
	var other: GarageSum = sum.copy()
	other.add_pc(_state(1).machines[0])
	other.watts[0] = 900.0
	equal(sum.speeds.size(), 1, "PCs")
	equal(sum.net(), before, "money")


func test_a_full_line_makes_the_exact_price_higher() -> void:
	var state: GameState = _state(1)
	_add_model(state, 40.0, 0.3)
	var sum: GarageSum = GarageSum.of(state)
	sum.can_rent = false
	sum.line = LineCatalog.from_text(JSON.stringify([
		TestLines.line("small", {"mbit": 5.0}), TestLines.second()])).first()
	var exact: float = sum.net()
	near(sum.users, 50.0, 0.001, "the line is full")
	check(sum.price > Market.fair_price(40.0), "the price")
	equal(sum.limit, "line", "the limit")
	sum.is_price_exact = false
	check(sum.net() < exact, "the fair price brings less")


func test_an_outage_costs_money_and_the_second_line_saves_it() -> void:
	var state: GameState = _state(1)
	_add_model(state, 40.0, 0.3)
	var sum: GarageSum = GarageSum.of(state)
	sum.can_rent = false
	var free: float = sum.net()
	sum.line = LinePlan.from_dict(TestLines.line("bad", {
		"mbit": 1e6, "outage_days": 10, "outage_low": 24, "outage_high": 24}))
	near(GarageSum.outage_share(sum.line), 0.1, 0.0001, "one day of ten")
	check(sum.net() < free, "the outages")
	sum.second = LinePlan.from_dict(TestLines.second({"mbit": 1e6}))
	near(sum.net(), free, 0.0001, "the second line")
