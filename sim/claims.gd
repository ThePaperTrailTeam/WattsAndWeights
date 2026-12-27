class_name Claims
extends GameArea
## What the world finds out about the models of the player: a source that nobody asked, or the questions of a public
## test in the training text. Its random numbers come from the seed of the game, so a save needs no random stream.
## Events: `data_case` with `name`, `source`, and `cost`; `test_result` with `name` and `score`; `test_cheat` with
## `name` and `score`.

const DAY: int = 24
const MONTH: int = 720
## The lawyers and the reporters look at a model with this quality or more.
const LEAST_QUALITY: float = 45.0
## The chance of a case in one month for a text with the risk 1.
const CHANCE: float = 0.05
const CASE_DAYS: float = 4.0
const LEAST_CASE: float = 300.0
const CASE_TRUST: float = 6.0
## The fame of a result as good as the usual model of the market, and the points that change it by the same amount.
const TEST_FAME: float = 4.0
const TEST_POINTS: float = 20.0
const MOST_TEST: float = 2.5
## The users need this many days to find the real quality.
const FIRST_DAY: int = 20
const LAST_DAY: int = 60
const CHEAT_TRUST: float = 25.0
const CHEAT_FAME: float = 5.0

## The results that the player showed to the world, by the id of the model: `score`, and `found`, the hour in which
## the users find the cheat, or 0.
var tests: Dictionary[int, Dictionary] = {}
## The models whose text already had its case.
var settled: Array[int] = []


func key() -> String:
	return "claims"


func step(state: GameState) -> void:
	if state.hour % DAY != 0:
		return
	for id: int in tests:
		if tests[id]["found"] > 0 and state.hour >= tests[id]["found"]:
			_find_cheat(state, id)
	if state.hour % MONTH == 0:
		_look_at_the_text(state)


## The models that people use now.
static func on_sale(state: GameState) -> Array[AiModel]:
	var found: Array[AiModel] = []
	if state.live_model() != null:
		found.append(state.live_model())
	for product: Products.Product in state.products().list:
		found.append(state.find_model(product.model_id))
	return found


func mail(state: GameState, event: Dictionary) -> void:
	if event["type"] == "data_case":
		state.mailbox.add("data_case", {"name": event["name"], "source": event["source"], "cost": event["cost"]}, state.hour)
	elif event["type"] == "test_cheat":
		state.mailbox.add("test_cheat", {"name": event["name"], "score": event["score"]}, state.hour)


func _look_at_the_text(state: GameState) -> void:
	for model: AiModel in on_sale(state):
		if settled.has(model.id) or model.quality < LEAST_QUALITY:
			continue
		if _random(state, "case %d" % model.id) < case_chance(state, model):
			settled.append(model.id)
			var cost: float = Rivals._price(state, CASE_DAYS, LEAST_CASE)
			state._pay("rivals", -cost)
			state.standing().add_trust(state, -CASE_TRUST, "A court looked at the text of %s." % model.name)
			state._events.append({"type": "data_case", "name": model.name, "source": _worst(model.recipe), "cost": roundi(cost)})


## The chance of a court case about the text of this model in one month.
static func case_chance(state: GameState, model: AiModel) -> float:
	return CHANCE * model.recipe.risk() * state.effect("case_risk")


## The name of the source with the largest risk.
static func _worst(recipe: Recipe) -> String:
	var worst: DataSource = null
	for id: String in recipe.data:
		var source: DataSource = DataSource.find(id)
		if worst == null or source.risk * recipe.data[id] > worst.risk * recipe.data[worst.id]:
			worst = source
	return worst.name


# ---------------------------------------------------------------- the public test

## The result that the model gets, which can be better than the model.
static func result_of(model: AiModel) -> int:
	return roundi(Scores.test_result(model.all_scores(), model.recipe.has_test))


func test_problem(state: GameState, model_id: int) -> String:
	if state.find_model(model_id) == null:
		return "Select a model that is ready."
	if tests.has(model_id):
		return "The world knows the result of this model: %d of 100." % tests[model_id]["score"]
	return ""


## Shows the result of the public test to the world.
func publish_test(state: GameState, model_id: int) -> String:
	var problem: String = test_problem(state, model_id)
	if not problem.is_empty():
		return problem
	var model: AiModel = state.find_model(model_id)
	var score: int = result_of(model)
	var usual: float = state.rivals().usual
	var share: float = clampf(1.0 + (float(score) - usual) / TEST_POINTS, 0.0, MOST_TEST)
	var found: int = 0
	if model.recipe.has_test:
		found = state.hour + DAY * (FIRST_DAY + int(_random(state, "cheat %d" % model_id) * float(LAST_DAY - FIRST_DAY)))
	tests[model_id] = {"score": score, "found": found}
	if share > 0.0:
		state.standing().add_fame(state, share * TEST_FAME, "%s got %d of 100 in the public test." % [model.name, score])
	state._events.append({"type": "test_result", "name": model.name, "score": score})
	return state._done()


func _find_cheat(state: GameState, model_id: int) -> void:
	tests[model_id]["found"] = 0
	var model: AiModel = state.find_model(model_id)
	if model == null:
		return
	state.standing().add_trust(state, -CHEAT_TRUST, "%s knew the questions of the test." % model.name)
	state.standing().add_fame(state, -CHEAT_FAME, "%s knew the questions of the test." % model.name)
	state._events.append({"type": "test_cheat", "name": model.name, "score": tests[model_id]["score"]})


static func _random(state: GameState, words: String) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("claims %d %s %d" % [state.rng.seed, words, state.hour])
	return rng.randf()


# ---------------------------------------------------------------- the save

func to_dict() -> Dictionary:
	var results: Array = []
	for id: int in tests:
		results.append({"id": id, "score": tests[id]["score"], "found": tests[id]["found"]})
	return {"tests": results, "settled": settled.duplicate()}


func read(data: Dictionary, _state: GameState) -> void:
	tests.clear()
	settled.clear()
	var reader: SaveReader = SaveReader.new()
	for id: int in reader.integers(data, "settled", 1, GameState.MAX_COUNT):
		settled.append(id)
	for entry: Dictionary in reader.dictionaries(data, "tests"):
		var one: SaveReader = SaveReader.new()
		var id: int = one.integer(entry, "id", 1, GameState.MAX_COUNT)
		var result: Dictionary = {"score": one.integer(entry, "score", 0, 100), "found": one.integer(entry, "found", 0, 1 << 40)}
		if one.ok:
			tests[id] = result
