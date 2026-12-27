extends TestCase
## The form for the training of a rack at night.


func test_the_form_shows_the_whole_rack() -> void:
	var s: GameState = _hall(4)
	s.start_shift(1)
	var form: TrainForm = TrainForm.new()
	form.show_rack(s, 1)
	var line: Control = form.team_label.get_parent() as Control
	check(line.visible and not form.team_slider.visible, "all servers work, so there is no choice")
	check(form.team_label.text.begins_with("4 PCs"), form.team_label.text)
	equal(form.start_button.text, "Train at night", "the button")
	check(not form.start_button.disabled, form.reason_label.text)
	var ids: Array[int] = s.shift_plan.crew(s, 1, form.size_slider.value, form.tokens_slider.value)
	var hours: float = ModelMath.train_hours(form.size_slider.value, form.tokens_slider.value, s.team_tflops(ids)) / s.team_outlook(ids)["speed"]
	equal(form.time_label.text, UiKit.game_time(ShiftPlan.clock_hours(s.hour, hours)), "the days have the waiting time in them")
	var name: String = form.name_field.text
	form.start_button.pressed.emit()
	equal(s.shift_plan.find(1).run.model.name, name, "the button gives the rack this model")
	form.show_rack(s, 1)
	check(form.start_button.disabled and form.reason_label.text.contains(name), "one model for each rack")
	form.show_machine(s, s.machines[0].id)
	equal(form.start_button.text, "Start training", "the form of one server is as before")
	form.free()


func test_the_form_warns_about_a_contract() -> void:
	var s: GameState = _hall(2)
	s.start_shift(1)
	var one: Contract = Contract.new()
	one.id = s._take_id()
	one.customer = ContractBook.CUSTOMERS[0]
	one.users = 50
	one.quality = 20
	one.start = s.hour
	one.end = s.hour + 1000
	s.contracts.append(one)
	var form: TrainForm = TrainForm.new()
	form.show_rack(s, 1)
	check(form.warning_label.visible and form.warning_label.text.contains("promise 50"), form.warning_label.text)
	check(not form.start_button.disabled, "the player can still do it")
	form.free()


func test_an_empty_rack_shows_no_error() -> void:
	var s: GameState = _hall(0)
	s.start_shift(1)
	var form: TrainForm = TrainForm.new()
	form.show_rack(s, 1)
	form.free()


func _hall(servers: int) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = 40 * 24 + 10
	s.open_office()
	s.open_hall()
	var model: AiModel = TrainingRules._new_model(s, "Test", 0.1, 1.0)
	model.quality = 60.0
	s.models.append(model)
	s.live_model_id = model.id
	for i: int in servers:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			var part: Part = parts.find("case_rack" if type == "case" else type)
			build.place(part)
			s.inventory.append(part.id)
		equal(s.assemble(build, "PC", Site.HALL), "", "a server")
	return s
