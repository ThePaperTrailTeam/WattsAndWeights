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


func _train(state: GameState, name: String) -> TrainingRun:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		state.inventory.append(type)
		build.place(state.catalog.find(type))
	equal(state.assemble(build, "Rig"), "", "a PC")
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


func test_the_model_has_a_way_to_the_chat() -> void:
	var state: GameState = _state()
	var model: AiModel = _add_model(state, "Kevin 0.1")
	var app: ModelsApp = _models(state)
	equal(app.chat_button.text, "Talk to Kevin 0.1", "the button")
	app.chat_button.pressed.emit()
	equal(_paths, ["computer/chat/%d" % model.id] as Array[String], "the window of the chat")
	app.free()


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
