extends TestCase
## A run with a recipe: what it needs, what its text costs, and the model that comes out.


func test_a_usual_run_has_the_quality_of_the_formula() -> void:
	var s: GameState = _state()
	equal(s.start_training(s.machines[0].id, "Plain", 0.1, 2.0), "", "it starts")
	var cash: float = s.cash
	_finish(s)
	equal(s.models[0].quality, ModelMath.quality(ModelMath.loss(0.1, 2.0, 1.0)), "exactly the same")
	equal(s.ledger.day_total(0, "data"), 0.0, "the text is free")
	check(cash > 0.0, "money")


func test_the_company_pays_for_the_text_at_the_start() -> void:
	var s: GameState = _state()
	var recipe: Recipe = _recipe(["licensed"])
	var cash: float = s.cash
	equal(s.start_training(s.machines[0].id, "Paid", 0.1, 2.0, [], recipe), "", "it starts")
	near(cash - s.cash, 50.0, 1e-6, "2 billion tokens")
	near(s.ledger.day_total(0, "data"), -50.0, 1e-6, "the ledger")
	_finish(s)
	near(s.models[0].quality, LabRules.expected(s, recipe, 0.1, 2.0).quality, 1e-9, "as the form says")
	check(s.models[0].quality > ModelMath.quality(ModelMath.loss(0.1, 2.0, 1.0)), "better than the usual text")
	s.cash = 10.0
	check("needs" in s.training_problem(s.machines[0].id, "Poor", 0.1, 2.0, [], recipe) or "costs" in s.training_problem(s.machines[0].id, "Poor", 0.1, 2.0, [], recipe), "too expensive")


func test_a_run_that_changes_the_recipe_later_does_not_change() -> void:
	var s: GameState = _state()
	var recipe: Recipe = _recipe(["books"])
	s.start_training(s.machines[0].id, "Fixed", 0.1, 2.0, [], recipe)
	recipe.bits = 8
	equal(s.runs[0].model.recipe.bits, 16, "the run has its own recipe")


func test_some_sources_need_something() -> void:
	var s: GameState = _state()
	check("20 users" in LabRules.source_problem(s, "users"), LabRules.source_problem(s, "users"))
	s.users = 20.0
	equal(LabRules.source_problem(s, "users"), "", "with users")
	check("no model yet" in LabRules.source_problem(s, "own"), LabRules.source_problem(s, "own"))
	_model(s, 30.0)
	equal(LabRules.source_problem(s, "own"), "", "with a model")
	check("12" in LabRules.source_problem(s, "books", 12.5), LabRules.source_problem(s, "books", 12.5))
	equal(LabRules.source_problem(s, "books", 12.0), "", "all of the books")


func test_each_copy_of_a_copy_is_worse() -> void:
	var s: GameState = _state()
	var last: float = 1.0
	for step: int in 3:
		var base: AiModel = _model(s, 30.0 + float(step))
		base.copies = step
		var made: AiModel = LabRules.expected(s, _recipe(["own"]), 0.2, 4.0)
		equal(made.copies, step + 1, "the copies")
		check(made.text_quality < last, "copy %d" % step)
		last = made.text_quality


func test_a_code_model_needs_a_good_chat_model_first() -> void:
	var s: GameState = _state()
	var recipe: Recipe = _recipe(["forum"])
	recipe.type = "code"
	check("quality 40" in LabRules.recipe_problem(s, recipe, 2.0), LabRules.recipe_problem(s, recipe, 2.0))
	_model(s, 41.0)
	equal(LabRules.recipe_problem(s, recipe, 2.0), "", "with a good one")
	recipe.type = "image"
	check("office" in LabRules.recipe_problem(s, recipe, 2.0), LabRules.recipe_problem(s, recipe, 2.0))


func test_a_fine_tune_is_short_and_starts_from_a_model() -> void:
	var s: GameState = _state()
	var base: AiModel = _model(s, 45.0)
	var recipe: Recipe = _recipe(["forum"])
	recipe.type = "code"
	recipe.base_id = base.id
	recipe.focus = "code"
	equal(s.start_training(s.machines[0].id, "Tuned", 9.0, 90.0, [], recipe), "", "the size comes from the first model")
	var run: TrainingRun = s.runs[0]
	equal(run.model.params_b, base.params_b, "size")
	near(run.model.tokens_b, 0.2, 1e-6, "a tenth of the text")
	_finish(s)
	var made: AiModel = s.models[1]
	check(made.score("code") > base.score("code") + 5.0, "code is better")
	check(made.score("safety") < base.score("safety"), "it forgets")
	near(made.tokens_b, 2.2, 1e-6, "it knows both texts")
	equal(made.tuned, 1, "tuned")
	recipe.type = "image"
	check("cannot learn" in LabRules._base_problem(s, recipe), LabRules._base_problem(s, recipe))


func test_an_open_model_of_a_rival_is_a_start() -> void:
	var s: GameState = _state()
	var recipe: Recipe = _recipe(["web"])
	recipe.base_rival = "nobody"
	check("no open model" in LabRules.recipe_problem(s, recipe, 1.0), "nobody")
	equal(LabRules.open_rivals(s).size(), 0, "not on the first day")
	s.hour = LabRules.OPEN_DAY * 24
	var open: Array[Rival] = LabRules.open_rivals(s)
	check(not open.is_empty(), "after some months")
	recipe.base_rival = open[0].company.id
	equal(LabRules.recipe_problem(s, recipe, 1.0), "", "now")
	var made: AiModel = LabRules.expected(s, recipe, 0.1, 1.0)
	equal(made.params_b, open[0].params_b, "size")
	check(made.quality < open[0].quality, "the open one is older")


func test_less_precision_fits_a_larger_model() -> void:
	var s: GameState = _state()
	var recipe: Recipe = Recipe.new()
	recipe.bits = 8
	var size: float = s.machines[0].usable_memory_gb() / 19.2 * 1.2
	check(not s.training_problem(s.machines[0].id, "Large", size, 2.0).is_empty(), "16 bits")
	equal(s.training_problem(s.machines[0].id, "Large", size, 2.0, [], recipe), "", "8 bits")
	near(LabRules.expected(s, recipe, 0.2, 4.0).quality, LabRules.expected(s, Recipe.new(), 0.2, 4.0).quality - Recipe.SMALL_COST, 1e-6, "it costs points")


func test_a_save_keeps_the_recipe() -> void:
	var s: GameState = _state()
	_model(s, 45.0)
	var recipe: Recipe = _recipe(["forum", "experts"])
	recipe.base_id = s.models[0].id
	recipe.has_test = true
	s.start_training(s.machines[0].id, "Tuned", 0.1, 2.0, [], recipe)
	var store: SaveStore = SaveStore.new("")
	var d: Dictionary = store._decode(JSON.parse_string(JSON.stringify(store._encode(s.to_dict()))))
	var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	equal(again.to_dict(), s.to_dict(), "all values")
	_finish(s)
	_finish(again)
	equal(again.models[1].all_scores(), s.models[1].all_scores(), "the same model")
	for name: String in ["recipe", "scores", "text_quality", "tuned", "copies"]:
		d["models"][0].erase(name)
	var old: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	check(old != null, "an old save loads")
	if old != null:
		check(old.models[0].recipe.is_usual(), "an old model is a usual one")
		near(Scores.mean(old.models[0].all_scores(), "chat"), 45.0, 1e-6, "its scores fit its quality")


# --------------------------------------------------------------------------------- helpers

func _recipe(ids: Array[String]) -> Recipe:
	var made: Recipe = Recipe.new()
	made.use_sources(ids)
	return made


func _finish(s: GameState) -> void:
	for i: int in 24 * 60:
		if s.runs.is_empty():
			return
		s.step_hour()
	check(false, "the run does not end")


func _model(s: GameState, quality: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Model %d" % model.id
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = quality
	s.models.append(model)
	return model


## A company with one PC that has a common card.
func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1, null, TestLines.unlimited())
	s.cash = 5000.0
	var b: PcBuild = PcBuild.new()
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		var part: Part = TestParts.make(type, {"id": type, "launch": "2019-01-01"})
		s.catalog.add(part)
		s.inventory.append(part.id)
		equal(b.place(part), null, type)
	equal(s.assemble(b, "Rig"), "", "assemble")
	return s
