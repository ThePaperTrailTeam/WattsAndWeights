extends TestCase
## The sources of the text, the recipe of a run, the types, and the five scores.

const CHAT: Dictionary[String, float] = {"knowledge": 0.35, "reasoning": 0.35, "code": 0.1, "safety": 0.2}


func test_the_usual_recipe_changes_nothing() -> void:
	var usual: Recipe = Recipe.new()
	check(usual.is_usual(), "a new recipe is the usual one")
	equal(usual.price(50.0), 0.0, "the usual text is free")
	equal(usual.train_memory_gb(0.5), ModelMath.train_memory_gb(0.5), "memory")
	for core: float in [20.0, 47.3, 80.0]:
		near(Scores.mean(Scores.of(core, usual, 0.3), "chat"), core, 1e-9, "the mean is the quality of the formula")


func test_the_parts_of_each_type_are_one() -> void:
	for type: ModelType in ModelType.all():
		var sum: float = 0.0
		for score: String in type.weights:
			check(Scores.ALL.has(score), "%s has the score %s" % [type.id, score])
			sum += type.weights[score]
		near(sum, 1.0, 1e-9, type.id)
	equal(ModelType.of("fax").id, "chat", "a type that is not there")
	equal(ModelType.of("chat").weights, CHAT, "the parts of a chat")


func test_better_text_costs_money_and_gives_a_better_model() -> void:
	var paid: Recipe = Recipe.new()
	paid.use_sources(["licensed", "experts"])
	near(paid.price(2.0), DataSource.find("licensed").price + DataSource.find("experts").price, 1e-9, "one billion of each")
	var free: float = Scores.mean(Scores.of(40.0, Recipe.new(), 0.3), "chat")
	check(Scores.mean(Scores.of(40.0, paid, 0.3), "chat") > free, "better")
	check(not paid.is_usual(), "not usual")


func test_the_text_decides_which_score_is_high() -> void:
	var forum: Recipe = Recipe.new()
	forum.use_sources(["forum"])
	var books: Recipe = Recipe.new()
	books.use_sources(["books"])
	var loud: Dictionary[String, float] = Scores.of(50.0, forum, 0.3)
	var old: Dictionary[String, float] = Scores.of(50.0, books, 0.3)
	check(loud["code"] > old["code"] + 20.0, "a forum knows code")
	check(old["safety"] > loud["safety"] + 10.0, "a book is polite")


func test_a_small_model_is_fast() -> void:
	near(Scores.speed(0.1), Scores.FAST, 1e-9, "0.1 billion")
	near(Scores.speed(1.0), Scores.FAST - Scores.SLOWER, 1e-9, "1 billion")
	equal(Scores.speed(1e9), 0.0, "never below zero")


func test_a_fine_tune_helps_less_each_time() -> void:
	var recipe: Recipe = Recipe.new()
	recipe.base_id = 1
	recipe.focus = "code"
	var first: Dictionary[String, float] = Scores.of(40.0, Recipe.new(), 0.3)
	var second: Dictionary[String, float] = Scores.tuned(first, recipe, 1.0, 0)
	var third: Dictionary[String, float] = Scores.tuned(second, recipe, 1.0, 1)
	near(second["code"] - first["code"], Scores.TUNED, 1e-9, "the first one")
	near(third["code"] - second["code"], Scores.TUNED * 0.5, 1e-9, "the second one")
	near(second["safety"], first["safety"] - Scores.FORGETS, 1e-9, "it forgets a little")
	equal(second["speed"], first["speed"], "the size is the same")


func test_the_test_questions_help_only_the_test() -> void:
	var scores: Dictionary[String, float] = Scores.of(40.0, Recipe.new(), 0.3)
	near(Scores.test_result(scores, true) - Scores.test_result(scores, false), Scores.CHEAT, 1e-9, "the result")
	var cheat: Recipe = Recipe.new()
	cheat.has_test = true
	equal(Scores.of(40.0, cheat, 0.3), scores, "the model is not better")


func test_a_recipe_comes_back_from_a_save() -> void:
	var recipe: Recipe = Recipe.new()
	recipe.type = "code"
	recipe.use_sources(["forum", "web", "books"])
	recipe.bits = 8
	recipe.base_id = 7
	recipe.focus = "safety"
	recipe.has_test = true
	equal(recipe.copy().to_dict(), recipe.to_dict(), "all values")
	for change: Array in [["type", "fax"], ["bits", 12], ["data", {"web": 0.4}], ["data", {"moon": 1.0}], ["data", []], ["focus", "speed"], ["base_id", -1]]:
		var entry: Dictionary = recipe.to_dict()
		entry[change[0]] = change[1]
		equal(Recipe.from_dict(entry).to_dict(), Recipe.new().to_dict(), "%s = %s" % change)
	equal(Recipe.from_dict({}).to_dict(), Recipe.new().to_dict(), "an old model")


func test_less_precision_needs_less_memory() -> void:
	var small: Recipe = Recipe.new()
	small.bits = 8
	near(small.train_memory_gb(1.0), 19.2 * Recipe.SMALL_MEMORY, 1e-9, "8 bits")


func test_a_bad_source_does_not_enter() -> void:
	equal(DataSource.from_text("[]").size(), 0, "no source")
	equal(DataSource.all().size(), 8, "the sources of the game")
	check(DataSource.find(DataSource.USUAL) != null, "the usual one")
