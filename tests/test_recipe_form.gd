extends TestCase
## The pages of the training form for the recipe and for the text.


func test_the_first_run_has_one_page() -> void:
	var s: GameState = _garage()
	var form: TrainForm = _form(s)
	check(not form.pages.visible, "no recipe before the first model")
	_add_model(s, 30.0)
	form.show_machine(s, s.machines[0].id)
	check(form.pages.visible and not form.recipe_form.kind_page.visible, "the pages are there, and the first one shows")
	form.pages.step(1)
	check(form.recipe_form.kind_page.visible, "the recipe")
	check(form.go_back() and not form.recipe_form.kind_page.visible, "one step back")
	check(not form.go_back(), "the next step closes the paper")
	form.free()


func test_the_sources_change_the_price_and_the_guess() -> void:
	var s: GameState = _garage()
	_add_model(s, 30.0)
	var form: TrainForm = _form(s)
	form.tokens_slider.value = 10.0
	var usual: float = form._plan.quality
	var cost: Control = form.text_cost_label.get_parent() as Control
	check(not cost.visible, "the web is free")
	form.recipe_form.ticks["experts"].pressed.emit()
	equal(form.recipe_form.recipe.data, {"web": 0.5, "experts": 0.5} as Dictionary[String, float], "two sources")
	check(cost.visible and form.text_cost_label.text == UiKit.money(600.0), form.text_cost_label.text)
	check(form._plan.quality > usual, "a better model")
	form.recipe_form.ticks["web"].pressed.emit()
	form.recipe_form.ticks["experts"].pressed.emit()
	equal(form.recipe_form.recipe.data.keys(), ["experts"], "the last source stays")
	check(form.recipe_form.ticks["users"].disabled, "nobody talks to the model yet")
	s.cash = 10.0
	form.refresh()
	check(form.start_button.disabled and form.reason_label.text.contains("training text"), form.reason_label.text)
	form.free()


func test_a_fine_tune_has_the_size_of_its_first_model() -> void:
	var s: GameState = _garage()
	var base: AiModel = _add_model(s, 30.0)
	var form: TrainForm = _form(s)
	form.size_slider.value = 0.3
	form.recipe_form.start_key.pressed.emit()
	equal(form.recipe_form.recipe.base_id, base.id, "the first model")
	check(not form.size_slider.editable and form.recipe_form.focus_marks.visible, "the size is fixed, and a score has to get better")
	check(form._size_label.text.begins_with("0.10"), form._size_label.text)
	form.recipe_form.focus_marks.mark_chosen.emit("code")
	form.name_field.text = "Tuned"
	form.start_button.pressed.emit()
	equal(s.runs.size(), 1, form.reason_label.text)
	equal(s.runs[0].model.recipe.focus, "code", "the run has the recipe")
	near(s.runs[0].model.params_b, 0.1, 0.0001, "the size")
	form.free()


func test_a_locked_type_shows_the_reason() -> void:
	var s: GameState = _garage()
	_add_model(s, 30.0)
	var form: TrainForm = _form(s)
	form.recipe_form.type_marks.mark_chosen.emit("video")
	check(form.start_button.disabled and form.reason_label.text.contains("Video"), form.reason_label.text)
	check(not form.recipe_form.start_key.reason.is_empty(), "no video model to start from")
	form.recipe_form.type_marks.mark_chosen.emit("chat")
	form.recipe_form.bits_marks.mark_chosen.emit("8")
	near(form.recipe_form.recipe.train_memory_gb(1.0), 0.6 * ModelMath.train_memory_gb(1.0), 0.001, "less memory")
	check(not form.start_button.disabled, form.reason_label.text)
	form.free()


func _form(s: GameState) -> TrainForm:
	var form: TrainForm = TrainForm.new()
	form.show_machine(s, s.machines[0].id)
	return form


func _add_model(s: GameState, quality: float) -> AiModel:
	var model: AiModel = TrainingRules._new_model(s, "Test", 0.1, 2.0)
	model.quality = quality
	s.models.append(model)
	return model


func _garage() -> GameState:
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

func test_the_paper_shows_the_builds_after_the_research() -> void:
	var s: GameState = GameState.create(Catalog.new(), 7)
	var form: RecipeForm = RecipeForm.new()
	form.reset(s)
	check(not form.design_marks.visible, "no line before the research")
	s.lab().done.append("experts")
	form.reset(s)
	check(form.design_marks.visible, "two builds now")
	form.design_marks.mark_chosen.emit(ModelDesign.EXPERTS)
	equal(form.recipe.design, ModelDesign.EXPERTS, "the player selects one")
	form.kind_page.free()
	form.text_page.free()
