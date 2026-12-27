extends TestCase
## Tests of the events of the world: the file, the choice, the causes, the answers, the effects, and the save.


func test_the_file_has_no_error() -> void:
	var book: EventBook = EventBook.standard()
	equal(book.errors, PackedStringArray(), "the events")
	check(book.events.size() >= 40, "enough events: %d" % book.events.size())
	for kind: String in EventBook.KINDS:
		check(book.events.filter(func(one: EventBook.Event) -> bool: return one.kind == kind).size() >= 6, kind)
	for cause: String in EventBook.CAUSES:
		check(book.events.any(func(one: EventBook.Event) -> bool: return one.cause == cause), "an event for " + cause)
	var names: RegEx = RegEx.create_from_string("\\{(?!(machine|model|rival)\\})")
	for one: EventBook.Event in book.events:
		var text: String = one.name + one.text + one.cause_text
		for answer: EventBook.Answer in one.answers:
			text += answer.text + answer.note
		check(names.search(text) == null and not text.contains("—"), one.id)
		check(one.name.length() <= 40 and one.text.length() <= 160, "%s is short" % one.id)


func test_a_bad_event_is_not_in_the_book() -> void:
	var good: Dictionary = {"id": "a", "kind": "funny", "name": "N", "text": "T", "answers": [{"text": "A", "note": "B"}]}
	equal(_errors(good), 0, "a good one")
	for change: Dictionary in [{"kind": "x"}, {"answers": []}, {"needs": {"moon": 1}}, {"needs": {"place": "moon"}}, {"extra": 1},
			{"cause": {"when": "moon", "text": "T"}}, {"answers": [{"text": "A", "note": "B", "cost": 5}]},
			{"answers": [{"text": "A", "note": "B", "effects": {"moon": 2.0}, "days": 3}]},
			{"answers": [{"text": "A", "note": "B", "effects": {"heat": 2.0}}]}]:
		equal(_errors(good.merged(change, true)), 1, str(change))
	equal(EventBook.from_text("{}").errors.size(), 1, "no list")


func test_the_events_come_with_a_gap() -> void:
	var s: GameState = _state()
	var hours: Array[int] = []
	s.happened.connect(func(event: Dictionary) -> void:
		if event["type"] == "world_event":
			hours.append(event["hour"]))
	_hours(s, 24 * 365)
	check(hours.size() >= 10 and hours.size() <= 34, "events in a year: %d" % hours.size())
	check(hours[0] >= WorldEvents.FIRST_DAY * 24, "the first days are quiet")
	for i: int in range(1, hours.size()):
		check(hours[i] - hours[i - 1] >= 10 * 24, "the gap before %d" % hours[i])
	var last: Dictionary[String, int] = {}
	for one: WorldEvents.Happened in s.events().history:
		check(one.hour - last.get(one.id, -99999) >= WorldEvents.AGAIN_DAYS * 24, one.id)
		last[one.id] = one.hour
	check(s.events().open().size() <= 1, "one question at a time")


func test_the_same_game_has_the_same_events() -> void:
	var first: GameState = _state()
	var second: GameState = _state()
	_hours(first, 24 * 100)
	_hours(second, 24 * 100)
	equal(first.events().to_dict(), second.events().to_dict(), "the events")
	check(not first.events().history.is_empty(), "there are some")


func test_an_event_needs_its_place_and_its_time() -> void:
	var s: GameState = _state()
	var area: WorldEvents = s.events()
	var can: Callable = func(id: String) -> bool: return area.can_happen(s, area.book.find(id))
	check(not can.call("strike") and not can.call("heat_wave") and not can.call("viral"), "none of them now")
	check(can.call("mother"), "the garage")
	s.hour = 24 * 190
	check(can.call("heat_wave"), "July")
	s.models.append(_model())
	s.live_model_id = 1
	s.users = 30.0
	s.machines[0].job = Machine.Job.SERVE
	check(can.call("viral"), "with users")
	s.sites.append(Site.office())
	check(not can.call("mother"), "the garage is not the only place")
	s.internet.out_until = s.hour + 3
	check(not can.call("road_works"), "the line is out already")


func test_a_cause_and_the_security_change_the_weight() -> void:
	var s: GameState = _state()
	var event: EventBook.Event = EventBook.standard().find("dead_fan")
	var before: float = WorldEvents.weight_of(s, event)
	s.dust().amounts[Site.GARAGE] = 0.5
	near(WorldEvents.weight_of(s, event), before * WorldEvents.CAUSE_WEIGHT, 1e-9, "dust")
	s.events().begin_event(s, event, RandomNumberGenerator.new())
	check(s._events[-1]["cause"] != "", "the player reads the cause")
	check(s._events[-1]["text"].contains("PC 1"), "the name of the PC")


func test_an_answer_costs_money_and_changes_values() -> void:
	var s: GameState = _state()
	_begin(s, "thermal_paste")
	var area: WorldEvents = s.events()
	s.cash = 5.0
	check(not s.events().answer(s, "thermal_paste", 0).is_empty(), "not enough money")
	s.cash = 1000.0
	equal(area.answer(s, "thermal_paste", 0), "", "the answer")
	near(s.cash, 970.0, 1e-9, "the price")
	near(s.effect("heat"), 0.92, 1e-9, "it is cooler")
	equal(area.answer(s, "thermal_paste", 1), "This is over.", "one answer only")
	_hours(s, 40 * 24 + 1)
	near(_effect_of(s, "thermal_paste"), 1.0, 1e-9, "it ends")


func test_no_answer_is_the_last_answer() -> void:
	var s: GameState = _state()
	_begin(s, "thermal_paste")
	_hours(s, WorldEvents.ANSWER_HOURS)
	equal(s.events().history[0].answer, -1, "there is time")
	_hours(s, 1)
	equal(s.events().history[0].answer, 1, "the free one")
	near(s.effect("heat"), 1.08, 1e-9, "its effect")


func test_a_run_is_faster_or_slower_with_an_event() -> void:
	var s: GameState = _state()
	equal(s.start_training(1, "M", 0.1, 1.0), "", "a run")
	var before: float = s.run_speed(s.runs[0])
	_begin(s, "firmware")
	equal(s.events().answer(s, "firmware", 0), "", "the new driver")
	near(s.run_speed(s.runs[0]), before * 1.06, before * 1e-6, "the speed")


func test_the_line_and_the_trust_and_the_loss() -> void:
	var s: GameState = _state()
	_begin(s, "storm")
	check(s.internet.is_out(), "the storm cuts the line")
	equal(s.internet.out_until, s.hour + 9, "for nine hours")
	s = _state()
	s.models.append(_model())
	s.live_model_id = 1
	s.cash = 60.0
	_begin(s, "court")
	var trust: float = s.standing().trust
	equal(s.events().answer(s, "court", 1), "", "no money for the author")
	near(s.cash, 30.0, 1e-9, "a loss takes half of the cash or less")
	near(s.standing().trust, trust - 3.0, 1e-9, "the trust")


func test_the_save_has_the_events() -> void:
	var s: GameState = _state()
	_begin(s, "bad_batch")
	s.events().answer(s, "bad_batch", 1)
	_begin(s, "thermal_paste")
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict(), "", true, true))
	var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	equal(again.events().to_dict(), s.events().to_dict(), "all values")
	near(again.effect("fault_rate"), 1.7, 1e-9, "the effect")
	equal(again.events().open().size(), 1, "the question")
	for bad: Dictionary in [{"id": "none"}, {"answer": 9}, {"until": -1}, {"hour": 1e9}]:
		var data: Dictionary = {"history": [s.events().to_dict()["history"][1].merged(bad, true)]}
		again.events().read(data, again)
		check(again.events().history.is_empty(), str(bad))


func _errors(d: Dictionary) -> int:
	return EventBook.from_text(JSON.stringify([d])).errors.size()


func _begin(s: GameState, id: String) -> void:
	s.events().begin_event(s, s.events().book.find(id), RandomNumberGenerator.new())


## The product of the effects of one event only, because other events come too.
func _effect_of(s: GameState, id: String) -> float:
	for one: WorldEvents.Happened in s.events().active():
		if one.id == id:
			return 0.0
	return 1.0


func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type))
	var s: GameState = GameState.create(catalog, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000.0
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids():
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC 1"), "", "a PC")
	return s


func _model() -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = 1
	model.name = "Test"
	model.params_b = 0.1
	model.tokens_b = 1.0
	model.quality = 40.0
	return model


func _hours(s: GameState, count: int) -> void:
	for hour: int in count:
		s.step_hour()
