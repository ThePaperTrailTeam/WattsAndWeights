extends TestCase
## The paper of a rack in the hall: its shift, its questions, and the way to the form of the night.

const SIZE: Vector2 = Vector2(1280.0, 720.0)


func _scene(servers: int) -> HallScene:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.server_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.open_office()
	s.open_hall()
	s.hour = 24 * 40 + 10
	for index: int in servers:
		var build: PcBuild = PcBuild.new()
		for id: String in TestParts.ids(Site.HALL):
			build.place(parts.find(id))
			s.inventory.append(id)
		equal(s.assemble(build, "Server %d" % index, Site.HALL), "", "a server")
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = 0.1
	model.tokens_b = 5.0
	model.quality = 50.0
	s.models.append(model)
	s.live_model_id = model.id
	var scene: HallScene = HallScene.new()
	scene.size = SIZE
	scene.bind(s)
	scene.enter()
	s.changed.connect(scene.refresh)
	scene.refresh()
	return scene


## The rack 1 with a training for the night.
func _with_training(scene: HallScene) -> void:
	scene.open("hall_1")
	scene.shift_paper.start_key.pressed.emit()
	scene.shift_paper.night_key.pressed.emit()
	scene.form.name_field.text = "Owl"
	scene.form.start_button.pressed.emit()


func test_the_paper_hangs_only_beside_a_rack() -> void:
	var scene: HallScene = _scene(2)
	var paper: ShiftPaper = scene.shift_paper
	check(not paper.visible, "not in the full hall")
	scene.open("hall_1")
	check(paper.visible and paper.title_label.text == "Rack 1", "beside the rack")
	scene.places[0].pressed.emit()
	check(not paper.visible and scene.keys.visible, "the paper of a server takes its place")
	scene.go_back()
	check(paper.visible, "and gives it back")
	paper.close_pressed.emit()
	equal([paper.visible, scene.view()], [false, "hall"], "its button leads to the full hall")
	scene.open("control")
	check(not paper.visible, "not in the control room")
	scene.free()


func test_the_paper_starts_a_shift_and_a_training() -> void:
	var scene: HallScene = _scene(2)
	var s: GameState = scene._state
	var paper: ShiftPaper = scene.shift_paper
	scene.open("hall_1")
	equal([paper.start_key.visible, paper.night_key.visible, paper.drop_key.visible, paper.end_key.visible],
			[true, false, false, false], "no shift")
	paper.start_key.pressed.emit()
	check(s.shift_plan.find(1) != null, "the shift")
	equal([paper.start_key.visible, paper.night_key.visible, paper.drop_key.visible, paper.end_key.visible],
			[false, true, false, true], "with a shift")
	equal([paper.day_label.text, paper.night_label.text], ["Serve Kevin", "Serve Kevin"], "nothing to train")
	paper.night_key.pressed.emit()
	equal([scene.form_paper.visible, scene.form_paper.title_label.text, paper.visible], [true, "Train at night", false], "the form")
	check(scene.go_back() and paper.visible and scene.view() == "hall_1", "the step back leads to the rack")
	paper.night_key.pressed.emit()
	scene.form.name_field.text = "Owl"
	scene.form.start_button.pressed.emit()
	equal([scene.form_paper.visible, paper.visible], [false, true], "the start closes the form")
	equal([paper.night_label.text, paper.done_label.text], ["Train Owl", "0 percent"], "the training")
	check(paper.help_label.text.contains("2 of 2 servers") and paper.help_label.text.contains("until 21:00"), paper.help_label.text)
	equal(paper.left_label.text, UiKit.game_time(s.shift_plan.hours_left(s, s.shift_plan.find(1))), "the time")
	scene.go_back()
	scene.spots["hall_1"].mouse_entered.emit()
	check(scene.label_text()[1].ends_with("W  at night Owl, 0 %"), scene.label_text()[1])
	scene.free()


func test_the_form_of_a_server_has_its_own_title_again() -> void:
	var scene: HallScene = _scene(1)
	scene.open("hall_1")
	scene.shift_paper.start_key.pressed.emit()
	scene.shift_paper.night_key.pressed.emit()
	scene.go_back()
	scene.shift_paper.end_key.pressed.emit()
	scene._state.stop(scene._state.machines[0].id)
	scene.places[0].pressed.emit()
	scene.keys.train_key.pressed.emit()
	equal([scene.form_paper.visible, scene.form_paper.title_label.text], [true, "Train a model"], "the form of the server")
	scene.go_back()
	check(scene.keys.visible, "its step back leads to the server")
	scene.free()


func test_a_training_ends_only_after_a_question() -> void:
	var scene: HallScene = _scene(1)
	var s: GameState = scene._state
	var paper: ShiftPaper = scene.shift_paper
	_with_training(scene)
	for key: PaperButton in [paper.drop_key, paper.end_key]:
		key.pressed.emit()
		check(paper.ask.is_asking() and scene.is_busy() and not scene.leave(), "a question")
		check(scene.go_back() and not paper.ask.is_asking() and scene.view() == "hall_1", "the step back closes it")
		check(s.shift_plan.find(1).run != null, "nothing is lost")
	paper.drop_key.pressed.emit()
	paper.ask.yes_button.pressed.emit()
	check(s.shift_plan.find(1) != null and s.shift_plan.find(1).run == null, "only the training ends")
	paper.end_key.pressed.emit()
	check(s.shift_plan.find(1) == null and not paper.ask.is_asking(), "with no training, there is no question")
	check(paper.start_key.visible, "a new shift is possible")
	scene.free()


func test_a_question_closes_when_the_model_is_ready() -> void:
	var scene: HallScene = _scene(1)
	var s: GameState = scene._state
	_with_training(scene)
	s.shift_plan.find(1).run.done_hours = s.shift_plan.find(1).run.total_hours - 0.5
	scene.shift_paper.drop_key.pressed.emit()
	for hour: int in 14:
		s.step_hour()
		scene.refresh()
	check(s.shift_plan.find(1).run == null and not scene.shift_paper.ask.is_asking(), "nothing to lose")
	check(scene.shift_paper.night_key.visible, "the next model")
	scene.free()


func test_the_paper_says_why_there_is_no_shift() -> void:
	var scene: HallScene = _scene(1)
	scene._state.live_model_id = 0
	scene.open("hall_1")
	check(scene.shift_paper.start_key.disabled and scene.shift_paper.start_key.tooltip_text.contains("release a model"), "no model")
	scene.free()
	scene = _scene(0)
	scene.open("hall_1")
	scene.shift_paper.start_key.pressed.emit()
	check(scene.shift_paper.night_key.disabled, "an empty rack has nothing to train")
	scene.free()


func test_a_server_leaves_its_night_with_no_question() -> void:
	var scene: HallScene = _scene(1)
	var s: GameState = scene._state
	_with_training(scene)
	for hour: int in 12:
		s.step_hour()
	scene.refresh()
	scene.places[0].pressed.emit()
	var run: TrainingRun = s.find_run(s.machines[0].id)
	check(run != null, "it is 22:00, so the server trains")
	check(scene.keys.stop_key.tooltip_text.contains("at 08:00"), scene.keys.stop_key.tooltip_text)
	scene.keys.run_key.pressed.emit()
	equal(scene.run_paper.left_label.text, UiKit.game_time(s.shift_plan.hours_left(s, s.shift_plan.find(1))), "the time has the days in it")
	scene.go_back()
	scene.keys.stop_key.pressed.emit()
	check(not scene.keys.ask.is_asking() and s.machines[0].job == Machine.Job.IDLE, "nothing is lost, so there is no question")
	check(s.shift_plan.find(1).run == run, "the run waits")
	scene.free()
