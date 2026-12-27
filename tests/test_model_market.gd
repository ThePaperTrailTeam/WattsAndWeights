extends TestCase
## The models program and the paper of a PC with a model that is not a chat.


func test_the_program_sells_a_code_model() -> void:
	var s: GameState = _state()
	var chat: AiModel = _model(s, "Kevin", "chat", 40.0)
	var code: AiModel = _model(s, "Brackets", "code", 50.0)
	s.release(chat.id)
	s.set_price(9.0)
	var app: ModelsApp = ModelsApp.new()
	app.bind(s)
	app.select(code.id)
	equal(app.score_labels["code"].text, str(roundi(code.score("code"))), "the score")
	check(app._recipe_label.text.begins_with("Type: Code, from zero"), app._recipe_label.text)
	check(app.reason_label.text.begins_with("Then users"), app.reason_label.text)
	app.release_button.pressed.emit()
	app.refresh()
	equal(s.live_model_id, chat.id, "the chat stays on sale")
	check(app.step_card.visible and app.serve_button.visible, "a PC must serve it")
	app.serve_button.pressed.emit()
	equal(s.machines[0].job, Machine.Job.HOST, "the PC serves it")
	app.enter_price("21")
	equal(s.products().find("code").price, 21.0, "the price of the code model")
	equal(s.price, 9.0, "the price of the chat stays")
	for i: int in 24 * 20:
		s.step_hour()
	app.refresh()
	check(not app.step_card.visible, "it has a PC")
	equal(app.users_label.text, UiKit.count(floori(s.products().paying_users(s, s.products().find("code")))), "the users")
	equal(app.price_field.text, "21.00", "the field")
	app.free()


func test_the_program_shows_the_public_test() -> void:
	var s: GameState = _state()
	var model: AiModel = _model(s, "Kevin", "chat", 40.0)
	model.recipe.has_test = true
	var app: ModelsApp = ModelsApp.new()
	app.bind(s)
	check(app.test_button.visible and app.test_label.text.contains("knows the questions"), app.test_label.text)
	app.test_button.pressed.emit()
	app.refresh()
	check(not app.test_button.visible and s.claims().tests.has(model.id), "one time for each model")
	app.free()


func test_the_player_changes_the_card() -> void:
	var s: GameState = _state()
	var model: AiModel = _model(s, "Kevin", "chat", 40.0)
	var app: ModelsApp = ModelsApp.new()
	app.bind(s)
	check(not app.card_editor.visible, "the choices are away")
	app.card_button.pressed.emit()
	app.card_editor.logos[4].pressed.emit()
	app.card_editor.colors[2].pressed.emit()
	app.card_editor.moods["poet"].pressed.emit()
	equal(model.card.to_dict(), {"logo": 4, "color": 2, "mood": "poet"}, "the card")
	check(app.card_editor.logos[4].is_on and not app.card_editor.logos[3].is_on, "one logo")
	check(not s.set_card(model.id, 99, 0, "poet").is_empty(), "no such logo")
	equal(GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans).models[0].card.to_dict(), model.card.to_dict(), "a save keeps it")
	app.free()


func test_the_paper_serves_a_product() -> void:
	var s: GameState = _state()
	var paper: JobPaper = JobPaper.new()
	paper.bind(s)
	paper.show_machine(s.machines[0].id)
	check(not paper.host_keys["code"].visible, "nothing on sale")
	s.release(_model(s, "Brackets", "code", 50.0).id)
	paper.refresh()
	check(paper.host_keys["code"].visible and paper.host_keys["code"].caption == "Serve Brackets", paper.host_keys["code"].caption)
	paper.host_keys["code"].pressed.emit()
	paper.refresh()
	equal(s.machines[0].product, "code", "it serves")
	check(paper.models_key.visible and paper.models_key.detail == "0 users", paper.models_key.detail)
	check(not paper.host_keys["code"].visible and paper.stop_key.visible, "one job")
	paper.free()


func _model(s: GameState, name: String, type: String, quality: float) -> AiModel:
	var model: AiModel = TrainingRules._new_model(s, name, 0.1, 2.0)
	model.recipe.type = type
	model.scores = Scores.of(quality, model.recipe, 0.1)
	model.quality = quality
	s.models.append(model)
	return model


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 5000.0
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(parts.find(type))
		s.inventory.append(type)
	equal(s.assemble(build, "PC"), "", "a PC")
	return s
