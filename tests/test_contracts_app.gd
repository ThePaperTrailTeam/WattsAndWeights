extends TestCase
## Tests of the program for the contracts of the office.

const SAVES: String = "user://test_contracts_app"
const TEXTS: Dictionary = {"carpet": {"name": "The carpet shop", "letter": "We sell carpets."}}

var _answers: Array[Callable] = []


func _state(quality: float = 50.0) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.cash = 5000.0
	var model: AiModel = AiModel.new()
	model.id = state._take_id()
	model.name = "Kevin"
	model.params_b = 0.05
	model.quality = quality
	state.models.append(model)
	state.release(model.id)
	state.open_office()
	return state


func _offer(state: GameState, until: int = 0) -> Contract:
	var one: Contract = Contract.new()
	one.id = state._take_id()
	one.customer = "carpet"
	one.users = 200
	one.quality = 45
	one.until = until
	state.contracts.append(one)
	return one


func _app(state: GameState) -> ContractsApp:
	var app: ContractsApp = ContractsApp.new()
	app.texts = TEXTS
	_answers.clear()
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray,
			answer: Callable) -> void: _answers.append(answer))
	app.bind(state)
	return app


func test_it_is_empty_with_no_offer() -> void:
	var app: ContractsApp = _app(_state())
	check(app.list.rows.is_empty() and not app.sign_button.visible, "nothing to sign")
	equal(app.badge(), 0, "the icon")
	app.free()


func test_an_offer_shows_its_words_and_what_is_missing() -> void:
	var state: GameState = _state()
	var one: Contract = _offer(state)
	var app: ContractsApp = _app(state)
	equal(app.list.rows[0].cells, PackedStringArray(["The carpet shop", "200", "45",
		UiKit.money(state.contract_pay(one) * 24.0), "New offer"]), "the row")
	equal(app.letter_label.text, "We sell carpets.", "the letter")
	check(app.terms_label.text.contains(UiKit.money(one.penalty_per_hour())), app.terms_label.text)
	check(app.state_label.text.contains("no end"), app.state_label.text)
	check(app.reason_label.visible and app.reason_label.text.contains("200"), "the office has no PC")
	check(not app.sign_button.disabled, "the player can still sign")
	equal(app.badge(), 1, "the icon")
	app.free()


## A contract that fits in the day only is down each night.
func test_an_offer_says_that_the_night_has_no_room() -> void:
	var state: GameState = _state()
	state.hour = 10
	state.open_hall()
	var parts: Array[Part] = []
	for type: String in PcBuild.SLOTS:
		parts.append(TestParts.rack_case() if type == "case" else TestParts.make(type, {"id": type}))
	var build: PcBuild = PcBuild.new()
	for part: Part in parts:
		state.catalog.add(part)
		state.inventory.append(part.id)
		build.place(part)
	equal(state.assemble(build, "Bertha", Site.HALL), "", "a server")
	state.start_shift(1)
	_offer(state).users = 50
	var app: ContractsApp = _app(state)
	check(not app.reason_label.visible, "one server is enough")
	equal(state.start_night_training(1, "Owl", 0.1, 20.0), "", "a training at night")
	app.refresh()
	check(app.reason_label.visible and app.reason_label.text.contains("At night") and app.reason_label.text.contains("serve 0"),
			app.reason_label.text)
	app.free()


func test_a_weak_model_cannot_sign() -> void:
	var state: GameState = _state(30.0)
	_offer(state)
	var app: ContractsApp = _app(state)
	check(app.sign_button.disabled, "not possible")
	equal(app.reason_label.text, state.sign_problem(state.contracts[0].id), "the reason")
	equal(app.badge(), 0, "the icon")
	app.free()


func test_the_player_signs_after_a_question() -> void:
	var state: GameState = _state()
	var one: Contract = _offer(state)
	var app: ContractsApp = _app(state)
	app.sign_button.pressed.emit()
	_answers[0].call(1)
	equal(state.offers().size(), 1, "the player said no")
	app.sign_button.pressed.emit()
	_answers[1].call(0)
	equal(state.signed_contracts().size(), 1, "signed")
	equal(app.list.rows[0].cells[4], "Starts soon", "the state")
	check(not app.sign_button.visible and not app.decline_button.visible, "nothing to sign")
	state.hour = one.start
	app.refresh()
	equal(app.list.rows[0].cells[4], "Works", "it runs")
	one.is_down = true
	one.down_hours = 3
	app.refresh()
	equal(app.list.rows[0].cells[4], "Down", "it is down")
	check(app.state_label.text.contains("Free hours left: 4"), app.state_label.text)
	app.free()


func test_the_player_declines() -> void:
	var state: GameState = _state()
	_offer(state, state.hour + 48)
	_offer(state)
	var app: ContractsApp = _app(state)
	check(app.state_label.text.contains(GameState.date_of(state.hour + 48)), app.state_label.text)
	app.decline_button.pressed.emit()
	equal(app.list.rows.size(), 1, "one is left")
	equal(app.list.selected, str(state.contracts[0].id), "it is selected")
	app.free()


func test_the_program_comes_with_the_office() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	check(not scene.desktop.icons["contracts"].visible, "not in the garage")
	main.state.open_office()
	scene.refresh()
	check(scene.desktop.icons["contracts"].visible, "after the move")
	main.free()
	remove_folder(SAVES)


func test_the_note_has_the_name_of_the_company_and_the_time_slows_down() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text('{"contract_down":{"fact":"{company} waits.","dry":["Oh."],"absurd":["Moths."]}}')
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	var computer: ComputerScene = main.scenes["computer"] as ComputerScene
	computer.contracts.texts = TEXTS
	main.show_scene("garage")
	main.clock.select(Main.NORMAL_SPEED + 1)
	main.state.happened.emit({"type": "contract_down", "customer": "carpet", "free": 7})
	equal(main._message.get("text"), "The carpet shop has no service.", "the note")
	equal(main._message.get("path"), "computer/contracts", "the way")
	equal(main.clock.index, Main.NORMAL_SPEED, "1x")
	main.free()
	remove_folder(SAVES)
