class_name LabRules
extends RefCounted
## What a recipe needs, what its text costs, and what comes out of the run. All functions are static.

## The talks of fewer users than this are no text.
const LEAST_USERS: float = 20.0
## Each copy of a copy keeps this part of the quality of its text.
const COPY_KEEPS: float = 0.75
## The same part after the research about copies.
const BETTER_COPY_KEEPS: float = 0.92
## The open model of a rival is an old one. It has this part of the quality of the one that they sell.
const OPEN_KEEPS: float = 0.75
## Before this day, no company gives a model away.
const OPEN_DAY: int = 90
const TOKENS_FOR_SIZE: float = 20.0


## Why this recipe is not possible for a run of this size, or an empty text.
static func recipe_problem(state: GameState, recipe: Recipe, tokens_b: float) -> String:
	var type: ModelType = ModelType.of(recipe.type)
	if not type.needs_site.is_empty() and state.find_site(type.needs_site) == null:
		return "A model of the type %s needs %s." % [type.name, SiteKind.of(type.needs_site).a_title]
	if Rivals.best_quality(state) < type.needs_quality:
		return "First train a model with the quality %d. Then you can make the type %s." % [roundi(type.needs_quality), type.name]
	if not recipe.is_tune() and not ModelDesign.problem(state, recipe.design).is_empty():
		return ModelDesign.problem(state, recipe.design)
	if recipe.is_tune():
		var problem: String = _base_problem(state, recipe)
		if not problem.is_empty():
			return problem
	for id: String in recipe.data:
		var problem: String = source_problem(state, id, tokens_b * recipe.data[id])
		if not problem.is_empty():
			return problem
	var price: float = recipe.price(tokens_b)
	return "" if price <= 0.0 or state.cash >= price else state._price_text("The training text", price)


## Why this source has no text of this size, or an empty text.
static func source_problem(state: GameState, source_id: String, tokens_b: float = 0.0) -> String:
	var source: DataSource = DataSource.find(source_id)
	if source.most > 0.0 and tokens_b > source.most + 0.0001:
		return "%s: there are only %s billion tokens." % [source.name, String.num(source.most, 1)]
	match source_id:
		"users":
			if state.users < LEAST_USERS:
				return "%s: you need %d users who talk to your model." % [source.name, roundi(LEAST_USERS)]
		"rival":
			if _teacher(state) == null:
				return "%s: no rival has a model on sale." % source.name
		"own":
			if best_model(state) == null:
				return "%s: you have no model yet." % source.name
	return ""


static func _base_problem(state: GameState, recipe: Recipe) -> String:
	if recipe.base_id > 0:
		var base: AiModel = state.find_model(recipe.base_id)
		if base == null:
			return "Select the model that the fine-tune starts from."
		if ModelType.of(base.recipe.type).family != ModelType.of(recipe.type).family:
			return "%s is of the type %s. It cannot learn to be of the type %s." % [
				base.name, ModelType.of(base.recipe.type).name, ModelType.of(recipe.type).name]
		return ""
	if ModelType.of(recipe.type).family != ModelType.of(ModelType.CHAT).family:
		return "The open models of the rivals only read and write text."
	return "" if open_rivals(state).any(func(one: Rival) -> bool: return one.company.id == recipe.base_rival) \
			else "This company has no open model."


## The companies with a model that everybody can load.
static func open_rivals(state: GameState) -> Array[Rival]:
	var found: Array[Rival] = []
	if state.hour / 24 >= OPEN_DAY and state.rivals() != null:
		for rival: Rival in state.rivals().list:
			if rival.company.is_open and not rival.is_closed and rival.quality > 0.0:
				found.append(rival)
	return found


## The rival with the best model, or null.
static func _teacher(state: GameState) -> Rival:
	var best: Rival = null
	for rival: Rival in (state.rivals().list if state.rivals() != null else [] as Array[Rival]):
		if not rival.is_closed and rival.quality > 0.0 and (best == null or rival.quality > best.quality):
			best = rival
	return best


## The model of the player that writes text for the next one.
static func best_model(state: GameState) -> AiModel:
	var best: AiModel = null
	for model: AiModel in state.models:
		if best == null or model.quality > best.quality:
			best = model
	return best


## The parameters and the tokens of the run. A fine-tune has the size of its first model and little text.
static func size_of(state: GameState, recipe: Recipe, params_b: float, tokens_b: float) -> Vector2:
	if recipe.base_id > 0:
		var base: AiModel = state.find_model(recipe.base_id)
		return Vector2(params_b, tokens_b) if base == null else Vector2(base.params_b, _tune_tokens(base.tokens_b))
	for rival: Rival in open_rivals(state):
		if rival.company.id == recipe.base_rival:
			return Vector2(rival.params_b, _tune_tokens(rival.params_b * TOKENS_FOR_SIZE))
	return Vector2(params_b, tokens_b)


static func _tune_tokens(tokens_b: float) -> float:
	return maxf(tokens_b * Recipe.TUNE_TEXT, Recipe.LEAST_TUNE)


## The data quality of the text, with the copies and the areas.
static func text_quality(state: GameState, recipe: Recipe) -> float:
	var sum: float = 0.0
	for id: String in recipe.data:
		var part: float = DataSource.find(id).quality
		if id == "own" and best_model(state) != null:
			part *= pow(copy_keeps(state), best_model(state).copies)
		sum += recipe.data[id] * part
	return sum * state.effect("data_quality")


static func copy_keeps(state: GameState) -> float:
	return BETTER_COPY_KEEPS if state.lab().has("copies") else COPY_KEEPS


static func _tuned_again(state: GameState) -> float:
	return Scores.TUNED_CAREFULLY if state.lab().has("tuning") else Scores.TUNED_AGAIN


## A model that is ready for its run, with no id and no name. A preview and the run use the same numbers.
static func prepare(state: GameState, recipe: Recipe, params_b: float, tokens_b: float) -> AiModel:
	var model: AiModel = AiModel.new()
	var size: Vector2 = size_of(state, recipe, params_b, tokens_b)
	# A vector has numbers of 32 bits, so a run from zero keeps its own ones.
	model.params_b = size.x if recipe.is_tune() else params_b
	model.tokens_b = size.y if recipe.is_tune() else tokens_b
	model.recipe = recipe.copy()
	model.text_quality = text_quality(state, recipe)
	if recipe.data.has("own") and best_model(state) != null:
		model.copies = best_model(state).copies + 1
	if recipe.base_id > 0 and state.find_model(recipe.base_id) != null:
		var base: AiModel = state.find_model(recipe.base_id)
		model.params_b = base.params_b
		model.recipe.design = base.recipe.design
		model.tuned = base.tuned + 1
		model.copies = maxi(model.copies, base.copies)
		model.scores = Scores.tuned(base.all_scores(), recipe, model.text_quality, base.tuned, _tuned_again(state))
	for rival: Rival in open_rivals(state):
		if rival.company.id == recipe.base_rival:
			model.params_b = rival.params_b
			model.recipe.design = ModelDesign.PLAIN
			model.tuned = 1
			var first: Dictionary[String, float] = Scores.of(rival.quality * OPEN_KEEPS, Recipe.new(), rival.params_b)
			model.scores = Scores.tuned(first, recipe, model.text_quality, 0)
	return model


## Gives the model its scores and its quality at the end of the run.
static func finish(state: GameState, model: AiModel) -> void:
	if model.recipe.is_tune():
		var first: AiModel = state.find_model(model.recipe.base_id)
		# The model knows the text of its first model too.
		model.tokens_b = model.tokens_b / Recipe.TUNE_TEXT if first == null else first.tokens_b + model.tokens_b
	else:
		var core: float = ModelMath.quality(ModelMath.loss(model.params_b, model.tokens_b, model.text_quality)) * state.effect("quality")
		if model.recipe.bits == 8:
			core = maxf(core - Recipe.SMALL_COST, 0.0)
		model.scores = Scores.of(minf(core, 100.0), model.recipe, model.params_b)
		if state.lab().has("red_team"):
			model.scores["safety"] = minf(model.scores["safety"] + Scores.RED_TEAM, 100.0)
		elif model.recipe.is_usual():
			model.quality = minf(core, 100.0)
			return
	model.quality = Scores.mean(model.scores, model.recipe.type)


## The quality that this recipe gives.
static func expected(state: GameState, recipe: Recipe, params_b: float, tokens_b: float) -> AiModel:
	var model: AiModel = prepare(state, recipe, params_b, tokens_b)
	finish(state, model)
	return model
