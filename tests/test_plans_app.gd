extends TestCase
## Tests of the program for the server plans of the hall.

const SAVES: String = "user://test_plans_app"

var _answers: Array[Callable] = []


func test_the_program_comes_with_the_hall() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.state.open_office()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	scene.refresh()
	check(not scene.desktop.icons["plans"].visible, "not in the office")
	main.state.open_hall()
	scene.refresh()
	check(scene.desktop.icons["plans"].visible, "with a hall")
	main.free()
	remove_folder(SAVES)


func test_it_is_empty_with_no_plan() -> void:
	var app: PlansApp = _app(_state())
	check(app.list.rows.is_empty() and not app._page.visible and not app.list.empty_text.is_empty(), "a hint")
	app.free()


func test_a_plan_shows_its_values() -> void:
	var s: GameState = _state()
	s.save_plan(_build(s), "Bertha")
	var app: PlansApp = _app(s)
	equal(app.list.rows[0].cells.slice(0, 2), PackedStringArray(["Bertha", UiKit.money(800.0 + PlanBook.BUILD_FEE)]), "the row")
	equal([app.price_label.text, app.name_field.text], [UiKit.money(800.0 + PlanBook.BUILD_FEE), "Bertha"], "the page")
	equal([app.serve_label.text, app.api_label.text], ["No number", "No number"], "no model")
	check(app.weak_label.text.contains("No model is live"), app.weak_label.text)
	check(app.serve_button.disabled and app.stop_button.disabled, "nothing to start or to stop")
	app.free()


func test_an_order_and_its_refusal() -> void:
	var s: GameState = _state()
	s.save_plan(_build(s), "Bertha")
	var app: PlansApp = _app(s)
	equal(app.order_button.text, "Order 4 copies for %s" % UiKit.money(4.0 * (800.0 + PlanBook.BUILD_FEE)), "four of them")
	check(app.after_label.visible and app.after_label.text.contains("day 43 at 08:00"), app.after_label.text)
	app.set_count(5)
	check(app.order_button.disabled and app.reason_label.visible and not app.after_label.visible, "one too many")
	check(app.reason_label.text.contains("4 free places"), app.reason_label.text)
	app.set_count(0)
	equal([app.count, app.less_button.disabled], [1, true], "one is the least")
	app.set_count(3)
	app.order_button.pressed.emit()
	equal(s.plan_book.waiting(), 3, "the order")
	equal(app.list.rows[0].cells[3], "0 + 3", "in the list")
	app.free()


func test_a_new_name_and_a_delete() -> void:
	var s: GameState = _state()
	s.save_plan(_build(s), "Bertha")
	var app: PlansApp = _app(s)
	check(app.rename_button.disabled, "the same name")
	app.name_field.text = "Gertrud"
	app.name_field.text_changed.emit("Gertrud")
	check(not app.rename_button.disabled, "a new name")
	app.rename_button.pressed.emit()
	equal([s.plan_book.plans[0].name, app.list.rows[0].cells[0]], ["Gertrud", "Gertrud"], "the name")
	app.delete_button.pressed.emit()
	_answers[0].call(1)
	equal(s.plan_book.plans.size(), 1, "the player said no")
	app.delete_button.pressed.emit()
	_answers[1].call(0)
	check(s.plan_book.plans.is_empty() and not app._page.visible, "the plan is gone")
	app.free()


func test_one_button_starts_all_copies_and_one_stops_them() -> void:
	var s: GameState = _state()
	s.save_plan(_build(s), "Bertha")
	s.order_copies(s.plan_book.plans[0].id, 4)
	while s.machines.is_empty():
		s.step_hour()
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = 0.1
	model.quality = 50.0
	s.models.append(model)
	s.release(model.id)
	var app: PlansApp = _app(s)
	equal(app.list.rows[0].cells[4], "4 free", "they wait")
	check(app.serve_button.text.contains("Kevin"), app.serve_button.text)
	app.serve_button.pressed.emit()
	equal(app.list.rows[0].cells[4], "4 serve", "they work")
	app.stop_button.pressed.emit()
	equal(app.list.rows[0].cells[4], "4 free", "they wait again")
	app.free()


func test_a_path_leads_to_a_plan() -> void:
	var s: GameState = _state()
	s.save_plan(_build(s), "Bertha")
	s.save_plan(_build(s, "gpu_big"), "Gertrud")
	var app: PlansApp = _app(s)
	var id: String = str(s.plan_book.plans[1].id)
	app.open(id)
	check(app.is_at(id) and app.name_field.text == "Gertrud", "the second plan")
	app.free()


func _state(has_hall: bool = true) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.make("gpu", {"id": "gpu_big", "watts": 150}))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = 40 * 24 + 10
	s.open_office()
	if has_hall:
		s.open_hall()
	return s


func _build(s: GameState, card_id: String = "gpu") -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(s.catalog.find({"case": "case_rack", "gpu": card_id}.get(type, type)))
	return build


func _app(s: GameState) -> PlansApp:
	var app: PlansApp = PlansApp.new()
	_answers.clear()
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray, answer: Callable) -> void:
		_answers.append(answer))
	app.bind(s)
	return app
