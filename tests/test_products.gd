extends TestCase
## The models that are not a chat: their users, their money, and their PCs.


func test_a_code_model_sells_beside_the_chat() -> void:
	var s: GameState = _state(2)
	s.release(_model(s, "chat", 45.0).id)
	equal(s.serve(s.machines[0].id), "", "the chat")
	var code: AiModel = _model(s, "code", 45.0)
	check("No model" in s.products().host_problem(s, s.machines[1].id, "code"), "nothing on sale")
	equal(s.release(code.id), "", "release")
	check(s.live_model_id != code.id, "the chat stays on sale")
	equal(s.products().host(s, s.machines[1].id, "code"), "", "serve")
	check("busy" in s.products().host_problem(s, s.machines[0].id, "code"), "one PC has one job")
	for i: int in 24 * 60:
		s.step_hour()
	var product: Products.Product = s.products().find("code")
	check(product.users > 1.0, "users %s" % product.users)
	check(s.users > 1.0, "the chat has users too")
	check(s.ledger.day_total(59, "products") > 0.0, "money")
	near(s.products().profit_per_hour(s) * 24.0, s.ledger.day_total(59, "products"), 0.2 * s.ledger.day_total(59, "products"), "the rate")


func test_no_product_changes_nothing() -> void:
	var s: GameState = _state(1)
	equal(s.products().profit_per_hour(s), 0.0, "no money")
	equal(s.products().to_dict(), {"list": []}, "an empty list")


func test_the_users_do_not_come_with_no_pc() -> void:
	var s: GameState = _state(1)
	s.release(_model(s, "code", 45.0).id)
	for i: int in 48:
		s.step_hour()
	equal(s.products().find("code").users, 0.0, "no PC")


func test_a_stop_ends_the_service() -> void:
	var s: GameState = _state(1)
	s.release(_model(s, "code", 45.0).id)
	s.products().host(s, s.machines[0].id, "code")
	equal(s.ports_used(), 1, "it needs a port")
	equal(s.stop(s.machines[0].id), "", "stop")
	equal([s.machines[0].job, s.machines[0].product], [Machine.Job.IDLE, ""], "free")


func test_a_price_changes_the_users() -> void:
	var s: GameState = _state(1)
	var model: AiModel = _model(s, "code", 45.0)
	s.release(model.id)
	var product: Products.Product = s.products().find("code")
	var fair: float = s.products().target_users(s, product)
	equal(s.products().set_price(s, "code", product.price * 3.0), "", "a high price")
	check(s.products().target_users(s, product) < fair * 0.5, "fewer users")
	check(not s.products().set_price(s, "code", 0.0).is_empty(), "too low")
	check(not s.products().set_price(s, "video", 10.0).is_empty(), "not on sale")
	check(Products.fair_price(model) > Market.fair_price(45.0), "programmers pay more")


func test_a_new_model_keeps_the_price_and_the_users() -> void:
	var s: GameState = _state(1)
	s.release(_model(s, "code", 45.0).id)
	var product: Products.Product = s.products().find("code")
	product.users = 12.0
	product.price = 31.0
	var next: AiModel = _model(s, "code", 55.0)
	equal(s.release(next.id), "", "release")
	equal([product.model_id, product.users, product.price], [next.id, 12.0, 31.0], "the same customers")
	check("already" in s.release_problem(next.id), "not two times")


func test_a_save_keeps_the_products() -> void:
	var s: GameState = _state(1)
	s.release(_model(s, "code", 45.0).id)
	s.products().host(s, s.machines[0].id, "code")
	for i: int in 48:
		s.step_hour()
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(again.to_dict(), s.to_dict(), "all values")
	for damaged: Variant in [{}, {"list": 3}, {"list": [{"type": "chat", "model_id": 1, "price": 5.0, "users": 0.0}]}, {"list": [{"type": "code", "model_id": 99, "price": 5.0, "users": 0.0}]}]:
		var d: Dictionary = s.to_dict()
		d["products"] = damaged
		var loaded: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
		equal(loaded.products().list.size(), 0, str(damaged))
		equal(loaded.machines[0].job, Machine.Job.IDLE, "its PC is free")


# --------------------------------------------------------------------------------- helpers

func _model(s: GameState, type: String, quality: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Model %d" % model.id
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = quality
	model.recipe.type = type
	s.models.append(model)
	return model


func _state(count: int) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1, null, TestLines.unlimited())
	s.cash = 5000.0
	for number: int in count:
		var b: PcBuild = PcBuild.new()
		for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
			var part: Part = TestParts.make(type, {"id": "%s_%d" % [type, number], "launch": "2019-01-01"})
			s.catalog.add(part)
			s.inventory.append(part.id)
			equal(b.place(part), null, type)
		equal(s.assemble(b, "Rig %d" % number), "", "assemble")
	return s
