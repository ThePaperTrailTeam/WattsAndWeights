extends TestCase
## Tests of the builds of a model, and of the rules of a recipe that the research opens.


func _office() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.hour = 24 * 200
	s.cash = 1e6
	equal(s.open_office(), "", "the office")
	return s


func _recipe(design: String) -> Recipe:
	var made: Recipe = Recipe.new()
	made.design = design
	return made


## A model that is ready, with this recipe.
func _add(s: GameState, recipe: Recipe) -> AiModel:
	var model: AiModel = LabRules.expected(s, recipe, 1.0, 20.0)
	model.id = s._take_id()
	model.name = "Model %d" % model.id
	s.models.append(model)
	return model


func test_a_build_needs_its_research() -> void:
	var s: GameState = _office()
	for design: String in [ModelDesign.EXPERTS, ModelDesign.THINKING]:
		check(LabRules.recipe_problem(s, _recipe(design), 1.0).contains("research"), "%s is closed" % design)
		for step: ResearchBook.Step in s.lab().book.all():
			if step.opens == design:
				s.lab().done.append(step.id)
		equal(LabRules.recipe_problem(s, _recipe(design), 1.0), "", "%s is open" % design)
	check(not ModelDesign.problem(s, "cube").is_empty(), "no such build")


func test_the_experts_need_memory_and_serve_more_users() -> void:
	var s: GameState = _office()
	var plain: AiModel = _add(s, _recipe(ModelDesign.PLAIN))
	var experts: AiModel = _add(s, _recipe(ModelDesign.EXPERTS))
	near(experts.recipe.train_memory_gb(1.0) / plain.recipe.train_memory_gb(1.0), 1.4, 1e-9, "the memory of the run")
	near(experts.work_b() / plain.work_b(), 0.55, 1e-9, "the work for a user")
	check(absf(experts.quality - plain.quality) < 2.0, "almost the same quality")


func test_a_reasoning_model_is_better_and_slower() -> void:
	var s: GameState = _office()
	var plain: AiModel = _add(s, _recipe(ModelDesign.PLAIN))
	var thinker: AiModel = _add(s, _recipe(ModelDesign.THINKING))
	near(thinker.score("reasoning") - plain.score("reasoning"), 11.0, 1e-6, "its reasoning")
	check(thinker.quality > plain.quality + 3.0, "its quality")
	near(thinker.work(), 1.7, 1e-9, "the work for a user")


func test_the_live_model_uses_its_build() -> void:
	var s: GameState = _office()
	var model: AiModel = _add(s, _recipe(ModelDesign.PLAIN))
	near(Market.capacity(1000.0, model.work_b()), Market.capacity(1000.0, 1.0), 1e-9, "a plain chat model as before")
	model.recipe.type = "voice"
	near(model.work(), ModelType.of("voice").work, 1e-9, "the type counts too")


func test_a_fine_tune_keeps_the_build_of_its_first_model() -> void:
	var s: GameState = _office()
	s.lab().done.append("experts")
	var first: AiModel = _add(s, _recipe(ModelDesign.EXPERTS))
	var tune: Recipe = _recipe(ModelDesign.THINKING)
	tune.base_id = first.id
	equal(LabRules.prepare(s, tune, 1.0, 1.0).recipe.design, ModelDesign.EXPERTS, "the build")


func test_the_red_team_and_careful_tunes_and_copies() -> void:
	var s: GameState = _office()
	var before: AiModel = _add(s, _recipe(ModelDesign.PLAIN))
	s.lab().done.append("red_team")
	var safe: AiModel = LabRules.expected(s, Recipe.new(), 1.0, 20.0)
	near(safe.score("safety") - before.score("safety"), Scores.RED_TEAM, 1e-6, "more safety")
	near(safe.quality - before.quality, Scores.RED_TEAM * 0.2, 1e-6, "and its part of the quality")
	var tune: Recipe = Recipe.new()
	tune.base_id = before.id
	before.tuned = 1
	var usual: float = LabRules.prepare(s, tune, 1.0, 1.0).score("knowledge")
	s.lab().done.append("tuning")
	check(LabRules.prepare(s, tune, 1.0, 1.0).score("knowledge") > usual + 1.0, "the second tune helps more")
	var copy: Recipe = Recipe.new()
	copy.use_sources(["own"])
	before.copies = 3
	var text: float = LabRules.text_quality(s, copy)
	s.lab().done.append("copies")
	check(LabRules.text_quality(s, copy) > text * 1.5, "a copy keeps more")


func test_a_save_keeps_the_build_and_an_old_recipe_is_plain() -> void:
	var recipe: Recipe = _recipe(ModelDesign.THINKING)
	equal(recipe.copy().design, ModelDesign.THINKING, "the build")
	var d: Dictionary = recipe.to_dict()
	d.erase("design")
	equal(Recipe.from_dict(d).design, ModelDesign.PLAIN, "no build")
	d["design"] = "cube"
	check(Recipe.from_dict(d).is_usual(), "a damaged one is the usual one")
