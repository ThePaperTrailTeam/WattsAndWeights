extends TestCase
## The cases about the text of a model, and the public test that a player can cheat.

var _events: Array[Dictionary] = []


func test_an_honest_result_brings_fame_and_no_trouble() -> void:
	var s: GameState = _state()
	var model: AiModel = _model(s, 60.0)
	var fame: float = s.standing().fame
	equal(s.claims().publish_test(s, model.id), "", "publish")
	check(s.standing().fame > fame, "people talk about it")
	equal(_types(), ["test_result"], "the event")
	check("knows the result" in s.claims().publish_test(s, model.id), "one time")
	_days(s, Claims.LAST_DAY + 2)
	check(not _types().has("test_cheat"), "nothing to find")


func test_a_cheat_gives_more_fame_and_then_takes_the_trust() -> void:
	var s: GameState = _state()
	var plain: AiModel = _model(s, 50.0)
	var cheat: AiModel = _model(s, 50.0)
	cheat.recipe.has_test = true
	equal(Claims.result_of(cheat) - Claims.result_of(plain), roundi(Scores.CHEAT), "the result is better")
	s.claims().publish_test(s, cheat.id)
	var trust: float = s.standing().trust
	_days(s, Claims.FIRST_DAY - 1)
	check(not _types().has("test_cheat"), "the users need some time")
	_days(s, Claims.LAST_DAY - Claims.FIRST_DAY + 2)
	equal(_types().count("test_cheat"), 1, "they find it one time")
	check(s.standing().trust < trust - 15.0, "the trust falls hard: %s" % s.standing().trust)


func test_a_risky_text_comes_to_court_one_time() -> void:
	var s: GameState = _state()
	s.cash = 50000.0
	var model: AiModel = _model(s, 60.0)
	model.recipe.use_sources(["rival"])
	s.release(model.id)
	_days(s, 30 * 80)
	equal(_types().count("data_case"), 1, "one case for one model")
	check(s.mailbox.mails().any(func(mail: Dictionary) -> bool: return mail["key"] == "data_case"), "a mail")
	check(s.ledger != null and s.claims().settled == [model.id], "settled")


func test_nobody_looks_at_a_clean_text_or_at_a_small_model() -> void:
	for change: Array in [["books", 60.0], ["rival", 30.0]]:
		var s: GameState = _state()
		var model: AiModel = _model(s, change[1])
		model.recipe.use_sources([change[0]] as Array[String])
		s.release(model.id)
		_days(s, 30 * 40)
		check(not _types().has("data_case"), "%s with %d" % change)


func test_a_save_keeps_the_tests() -> void:
	var s: GameState = _state()
	var model: AiModel = _model(s, 50.0)
	model.recipe.has_test = true
	s.claims().publish_test(s, model.id)
	s.claims().settled.append(model.id)
	var made: Claims = Claims.new()
	made.read(s.claims().to_dict(), s)
	equal(made.to_dict(), s.claims().to_dict(), "all values")
	for damaged: Dictionary in [{}, {"tests": 4, "settled": "x"}, {"tests": [{"id": 1}], "settled": []}]:
		made.read(damaged, s)
		equal(made.to_dict(), {"tests": [], "settled": []}, str(damaged))


# --------------------------------------------------------------------------------- helpers

func _types() -> Array:
	return _events.map(func(event: Dictionary) -> String: return event["type"])


## Only this area works, so that the other companies do not change the fame.
func _days(s: GameState, count: int) -> void:
	for day: int in count:
		s.hour += 24
		s.claims().step(s)
		s._send()


func _state() -> GameState:
	_events = []
	var s: GameState = GameState.create(Catalog.new(), 3, null, TestLines.unlimited())
	s.happened.connect(func(event: Dictionary) -> void:
		if event["type"] in ["test_result", "test_cheat", "data_case"]:
			_events.append(event))
	return s


func _model(s: GameState, quality: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Model %d" % model.id
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = quality
	s.models.append(model)
	return model
