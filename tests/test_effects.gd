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
