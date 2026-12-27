extends TestCase
## Tests of the research: the steps of the file, the points, and what each step changes.


func _office() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.hour = 24 * 200
	s.cash = 1e6
	equal(s.open_office(), "", "the office")
	return s


func _model(quality: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = 1
	model.name = "Test"
	model.params_b = 1.0
	model.tokens_b = 20.0
	model.quality = quality
	return model


func test_the_file_has_five_branches_with_five_steps() -> void:
	var book: ResearchBook = ResearchBook.standard()
	equal(Array(book.errors), [], "no problem in the file")
	var opened: Array[String] = []
	for branch: String in ResearchBook.BRANCHES:
		var steps: Array[ResearchBook.Step] = book.of_branch(branch)
		equal(steps.size(), 5, branch)
		for index: int in range(1, steps.size()):
			check(steps[index].cost > steps[index - 1].cost, "%s costs more" % steps[index].id)
		equal(steps[-1].place, Site.HALL, "the last step of %s waits for the hall" % branch)
	for step: ResearchBook.Step in book.all():
		check(not step.effects.is_empty() or not step.opens.is_empty(), "%s does something" % step.id)
		if not step.opens.is_empty():
			opened.append(step.opens)
	for rule: String in ResearchBook.OPENS:
		check(rule.is_empty() or opened.has(rule), "a step opens %s" % rule)


func test_all_steps_together_change_a_value_by_two_at_most() -> void:
	var lab: Lab = Lab.new()
	for step: ResearchBook.Step in lab.book.all():
		lab.done.append(step.id)
	lab._count_factors()
	for name: String in GameState.EFFECTS:
		check(lab.effect(name) >= 0.5 and lab.effect(name) <= 2.0, "%s: %.2f" % [name, lab.effect(name)])
	check(lab.effect("serve_memory") >= GameState.LEAST_MEMORY, "a save checks the memory with the least part")


func test_a_bad_step_is_not_in_the_book() -> void:
	var good: Dictionary = {"id": "a", "name": "A", "about": "B", "branch": "data", "cost": 10, "effects": {"heat": 0.9}}
	for bad: Array in [["id", 1], ["branch", "none"], ["cost", 0], ["place", "moon"], ["opens", "door"],
			["effects", {"luck": 1.1}], ["effects", {"heat": 9.0}]]:
		var entry: Dictionary = good.duplicate(true)
		entry[bad[0]] = bad[1]
		var book: ResearchBook = ResearchBook.from_text(JSON.stringify([entry, good]))
		equal([book.errors.size(), book.all().size()], [1, 1], "%s" % [bad])
	equal(ResearchBook.from_text("[").errors.size(), 1, "no JSON")
	equal(ResearchBook.from_text(JSON.stringify([good, good])).errors.size(), 1, "the same id two times")


func test_a_step_needs_the_office_and_the_one_before_it() -> void:
	var s: GameState = GameState.create(Catalog.new(), 7)
	check(s.lab().start(s, "mixed").contains("office"), "not in the garage")
	s = _office()
	check(s.lab().start(s, "checkpoints").contains("Mixed precision"), "the first step comes first")
	check(not s.lab().start(s, "nothing").is_empty(), "no such step")
	equal(s.lab().start(s, "mixed"), "", "the first step")
	s.lab().done.append_array(["mixed", "checkpoints", "schedule", "sharding"])
	check(s.lab().start(s, "compiler").contains("a hall"), "the last step waits for the hall")
	check(s.lab().start(s, "mixed").contains("ready"), "one time only")


func test_the_points_finish_the_step_and_the_rest_stays() -> void:
	var s: GameState = _office()
	s.models.append(_model(0.0))
	var before: float = s.train_memory_gb(1.0)
	s.lab().start(s, "mixed")
	s.lab().add(9.0)
	s.step_hour()
	equal(s.lab().done, [] as Array[String], "one point is missing")
	s.lab().add(3.0)
	var events: Array[Dictionary] = []
	s.happened.connect(func(event: Dictionary) -> void: events.append(event))
	s.step_hour()
	equal(s.lab().done, ["mixed"] as Array[String], "ready")
	near(s.lab().points, 2.0, 1e-9, "the rest")
	equal(s.lab().topic, "", "the player selects the next one")
	near(s.train_memory_gb(1.0), before * 0.88, 1e-6, "less memory")
	equal(events.filter(func(event: Dictionary) -> bool: return event["type"] == "research_done").size(), 1, "one event")


func test_only_a_better_model_gives_points() -> void:
	var s: GameState = _office()
	s.models.append(_model(30.0))
	s.step_hour()
	near(s.lab().points, 30.0 * Lab.FOR_QUALITY, 1e-6, "the first model")
	s.models.append(_model(30.0))
	s.step_hour()
	near(s.lab().points, 30.0 * Lab.FOR_QUALITY, 1e-6, "the same quality gives nothing")
	s.models[1].quality = 34.0
	s.step_hour()
	near(s.lab().points, 34.0 * Lab.FOR_QUALITY, 1e-6, "four more points")


func test_the_garage_gives_no_points() -> void:
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.models.append(_model(30.0))
	s.step_hour()
	equal(s.lab().points, 0.0, "no whiteboard")


func test_the_save_keeps_the_research() -> void:
	var s: GameState = _office()
	s.lab().done.append("mixed")
	s.lab()._count_factors()
	s.lab().start(s, "checkpoints")
	s.lab().add(4.5)
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(again.lab().to_dict(), s.lab().to_dict(), "all values")
	near(again.effect("train_memory"), 0.88, 1e-9, "the effect")


func test_an_old_save_gets_no_points_for_its_models() -> void:
	var s: GameState = _office()
	s.models.append(_model(50.0))
	s._next_id = 5
	var d: Dictionary = s.to_dict()
	d.erase("lab")
	var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	again.step_hour()
	equal(again.lab().points, 0.0, "nothing")
	d["lab"] = {"done": ["mixed", "mixed", "gone"], "points": 3.0, "total": 3.0, "topic": "gone", "seen": 50.0}
	again = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	equal([again.lab().done, again.lab().topic], [["mixed"] as Array[String], ""], "a step that is gone is not in the save")
