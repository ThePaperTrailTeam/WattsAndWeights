extends TestCase
## Tests of the models in their window.

const PAST: String = "2019-01-31"

var _paths: Array[String] = []


func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": PAST}))
	return GameState.create(catalog, 1)


func _add_model(state: GameState, name: String, quality: float = 40.0) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = state._take_id()
	model.name = name
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = quality
	state.models.append(model)
	return model


func _assemble(state: GameState) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		state.inventory.append(type)
		build.place(state.catalog.find(type))
	equal(state.assemble(build, "Rig"), "", "a PC")


func _train(state: GameState, name: String) -> TrainingRun:
	_assemble(state)
	equal(state.start_training(state.machines[-1].id, name, 0.1, 1.0), "", "a run")
	return state.runs[-1]


func _models(state: GameState) -> ModelsApp:
	var app: ModelsApp = ModelsApp.new()
	_paths.clear()
	app.go_wanted.connect(func(path: String) -> void: _paths.append(path))
	app.bind(state)
	return app


func test_the_list_has_models_and_runs() -> void:
	var state: GameState = _state()
	var old: AiModel = _add_model(state, "Old")
	var new: AiModel = _add_model(state, "New", 61.0)
	state.release(old.id)
	var run: TrainingRun = _train(state, "Next")
	var app: ModelsApp = _models(state)
	equal(app.list.ids(), ["run/%d" % run.model.id, str(new.id), str(old.id)] as Array[String],
			"the runs, and then the newest model")
	equal(app.selected_id, old.id, "the live model comes first")
	equal(app.list.rows[2].cells[1], "On sale", "its state")
	equal(app.list.rows[1].cells[1], "Not on sale", "the state of the other one")
	equal(app.list.rows[1].cells[2], "61", "the quality")
	app.list.picked.emit("run/%d" % run.model.id)
	check(app.run_card.visible and app.run_label.text.contains("Next"), app.run_label.text)
	app.run_button.pressed.emit()
	equal(_paths, ["rack/%d" % run.machine_id] as Array[String], "the way to the PC")
	while not state.runs.is_empty():
		state.step_hour()
	app.refresh()
	equal(app.selected_id, run.model.id, "the model of the run shows after its end")
	check(not app.run_card.visible, "with its values")
	app.free()


func test_a_first_run_has_its_page() -> void:
	var state: GameState = _state()
	var app: ModelsApp = _models(state)
	check(app.empty_card.visible and app.empty_label.text.contains("Build a PC"), "no PC and no model")
	_train(state, "Kevin 0.1")
	app.refresh()
	check(not app.empty_card.visible and app.run_label.text.contains("Kevin 0.1"), app.run_label.text)
	app.free()


## In the day, the run of a night is not one of the runs, but the player must see it all the same.
func test_a_run_that_waits_for_the_night_is_in_the_list() -> void:
	var state: GameState = _state()
	state.catalog.add(TestParts.rack_case())
	state.catalog.add(TestParts.server_case())
	state.cash = 1000000.0
	state.open_office()
	state.open_hall()
	state.hour = 24 * 40 + 10
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(Site.HALL):
		state.inventory.append(id)
		build.place(state.catalog.find(id))
	equal(state.assemble(build, "Server", Site.HALL), "", "a server")
	state.release(_add_model(state, "Old").id)
	equal(state.start_shift(1) + state.start_night_training(1, "Owl", 0.1, 1.0), "", "the night")
	check(state.runs.is_empty(), "it is day")
	var run: TrainingRun = state.shift_plan.find(1).run
	var app: ModelsApp = _models(state)
	equal(app.list.rows[0].id, "run/%d" % run.model.id, "the list")
	app.list.picked.emit("run/%d" % run.model.id)
	check(app.run_card.visible and app.run_label.text.contains("Owl is in training at night in rack 1"), app.run_label.text)
	app.run_button.pressed.emit()
	equal(_paths, ["hall/hall_1"] as Array[String], "the way to the rack")
	app.free()


func test_the_model_has_a_way_to_the_chat() -> void:
	var state: GameState = _state()
	var model: AiModel = _add_model(state, "Kevin 0.1")
	var app: ModelsApp = _models(state)
	equal(app.chat_button.text, "Talk to Kevin 0.1", "the button")
	app.chat_button.pressed.emit()
	equal(_paths, ["computer/chat/%d" % model.id] as Array[String], "the window of the chat")
	app.free()


func test_a_larger_model_says_how_many_users_have_room() -> void:
	var state: GameState = _state()
	var small: AiModel = _add_model(state, "Kevin 0.1")
	_assemble(state)
	equal(state.release(small.id), "", "the small model is live")
	equal(state.serve(state.machines[-1].id), "", "the PC serves")
	var large: AiModel = _add_model(state, "Kevin 0.4", 50.0)
	large.params_b = small.params_b * 4.0
	var room: float = state.capacity()
	check(room > 4.0, "the PC serves users")
	equal(ModelsApp.room_words(state, large),
			" It is larger, so your PCs can serve %s users with it, and not %s." % [
			UiKit.count(floori(room / 4.0)), UiKit.count(floori(room))], "the larger model")
	equal(ModelsApp.room_words(state, _add_model(state, "Kevin 0.1 again")), "", "the same size says nothing")


func _time(what: String, action: Callable) -> void:
	var times: Array[float] = []
	for number: int in 9:
		var start: int = Time.get_ticks_usec()
		action.call()
		times.append(float(Time.get_ticks_usec() - start) / 1000.0)
	times.sort()
	print("models, %s: %.2f ms" % [what, times[4]])
	check(times[4] < time_limit(16.0), "%s takes %.1f ms" % [what, times[4]])


func test_50_models_are_fast() -> void:
	var state: GameState = _state()
	for number: int in 50:
		_add_model(state, "Model %d" % number, float(number))
	state.release(state.models[9].id)
	var app: ModelsApp = _models(state)
	_time("open", func() -> void:
		app.bind(state)
		app.open(""))
	_time("refresh", func() -> void:
		state.users += 1.0
		app.refresh())
	app.free()
