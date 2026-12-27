extends TestCase
## The effects of the areas on the rules of the company.


class Push extends GameArea:
	var keys: Array[String] = []
	var by: float = 2.0

	func key() -> String:
		return "test_push"

	func effect(name: String) -> float:
		return by if keys.has(name) else 1.0


func test_each_effect_changes_its_value() -> void:
	var s: GameState = _state()
	var push: Push = Push.new()
	s.areas.append(push)
	s.models.append(_model())
	s.live_model_id = 1
	s.price = 20.0
	var machine: Machine = s.machines[0]
	machine.job = Machine.Job.SERVE
	var values: Callable = func() -> Dictionary: return {
		"train_speed": TrainingRules.training_speed(s, 20.0), "serve_users": s.capacity(),
		"user_growth": 1.0 + s.user_growth(), "users_wanted": s.target_users(), "fair_price": s.fair_price(),
		"contract_pay": s.contract_pay(_contract()), "power_price": s.electricity(1000.0),
		"api_demand": _customers(s),
		"data_quality": LabRules.text_quality(s, Recipe.new()), "quality": LabRules.expected(s, Recipe.new(), 0.1, 2.0).quality,
		"train_memory": s.train_memory_gb(1.0), "serve_memory": s.serve_memory_gb(s.models[0]),
		"heat": s.temperature_at(1000.0) - RoomPower.ROOM_C, "network": _network(s),
		"case_risk": Claims.case_chance(s, _risky()), "fault_rate": FaultRules.rate_of(s, Site.office()),
		"part_price": _price(s, "case"), "card_price": _price(s, "gpu"), "memory_price": _price(s, "memory"),
		"attack_risk": WorldEvents.weight_of(s, EventBook.standard().find("attack")),
	}
	var before: Dictionary = values.call()
	equal(before.keys(), Array(GameState.EFFECTS), "each key has a test")
	for key: String in GameState.EFFECTS:
		push.keys = [key]
		var after: Dictionary = values.call()
		check(before[key] > 0.0, "%s has a value" % key)
		near(after[key], before[key] * 2.0, before[key] * 1e-6, key)
	push.keys = ["fair_price"]
	s.price = 40.0
	near(s.target_users(), before["users_wanted"], 1e-6, "at double the price, the same users")


func test_the_contracts_pay_what_the_rate_says() -> void:
	var s: GameState = _state()
	var push: Push = Push.new()
	push.keys = ["contract_pay"]
	s.areas.append(push)
	var one: Contract = _contract()
	s.hour = 24
	one.start = s.hour
	one.end = s.hour + 24 * 90
	s.contracts.append(one)
	near(s.contract_money_per_hour(), one.pay_per_hour() * 2.0, 1e-9, "the rate")


## The customers that an API with many of them loses in one day, as the goal that they fall to.
func _customers(s: GameState) -> float:
	var most: float = ApiDesk.goal(80.0, ApiDesk.market_price(80.0), s.effect("api_demand"))
	return most


## The price of a part with a half of the usual price, so that the doubled one is below the limit.
func _price(s: GameState, id: String) -> float:
	var part: Part = s.catalog.find(id)
	part.base_price = 1000.0
	part.launch = "2010-01-01"
	s.hour = 24 * 365 * 8
	s.catalog.priced_for = ""
	PriceCurve.update(s)
	s.hour = 0
	return part.price


## The network of the first PC, as if it stood in the office.
func _network(s: GameState) -> float:
	s.sites.append(Site.office())
	s.machines[0].site_id = Site.OFFICE
	var gbit: float = TrainingRules._network_gbit(s, [s.machines[0].id])
	s.machines[0].site_id = Site.GARAGE
	s.sites.pop_back()
	return gbit


func _risky() -> AiModel:
	var model: AiModel = _model()
	model.recipe.use_sources(["forum"])
	return model


func test_the_heat_is_the_same_effect_in_each_place() -> void:
	var s: GameState = _state()
	var office: Site = Site.office()
	s.sites.append(office)
	var before: Array[float] = [s.heat_change(), s.heat_change(Site.OFFICE), s.site_temperature(office, 5000.0)]
	var push: Push = Push.new()
	push.keys = ["heat"]
	push.by = 0.5
	s.areas.append(push)
	near(1.0 + s.heat_change(), (1.0 + before[0]) * 0.5, 1e-9, "the garage")
	near(1.0 + s.heat_change(Site.OFFICE), (1.0 + before[1]) * 0.5, 1e-9, "one watt in the office")
	near(s.site_temperature(office, 5000.0) - 20.0, (before[2] - 20.0) * 0.5, 1e-9, "the room of the office")


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids():
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC"), "", "a PC")
	return s


func _model() -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = 1
	model.name = "Test"
	model.params_b = 0.1
	model.tokens_b = 1.0
	model.quality = 40.0
	return model


func _contract() -> Contract:
	var one: Contract = Contract.new()
	one.users = 10
	one.quality = 40
	return one
