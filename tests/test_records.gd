extends TestCase
## The achievements of a game, and the file for all games.

const DAY: int = 24
const FOLDER: String = "user://test_records"


func test_each_record_has_its_words_and_its_source() -> void:
	var from_events: Array = Records.AT_ONCE.values() + Records.COUNTED.values().map(func(row: Array) -> String: return row[0]) + ["challenge"]
	for id: String in Records.ALL:
		for part: String in ["name", "about"]:
			check(RecordsPage.text(id, part) != id, "%s: %s" % [id, part])
		# A new game has none of them, and no unknown id is in the list.
		check(not Records.is_true(_state(), id), id)
	for id: String in from_events:
		check(Records.ALL.has(id), id)
	equal(RecordsPage.name_of(["hot", "dust", "gift"]), "It runs hot, and 2 more", "more than one")


func test_the_midnight_gives_what_the_state_shows() -> void:
	var s: GameState = _state()
	s.cash = 2e6
	s.repairs_done = 10
	s.standing().trust = 90.0
	var events: Array[Dictionary] = []
	s.happened.connect(func(event: Dictionary) -> void: events.append(event))
	s.records().step(s)
	s._send()
	equal(s.records().done, ["fix_10", "cash_million", "loved"], "three records")
	equal(events, [{"type": "record", "records": ["fix_10", "cash_million", "loved"], "count": 3, "hour": 0}], "one event")
	s.records().step(s)
	equal(s.records().done.size(), 3, "each one comes one time")


func test_the_best_model_needs_the_true_quality() -> void:
	var s: GameState = _state()
	var model: AiModel = AiModel.new()
	model.id = 1
	model.quality = 50.0
	s.models.append(model)
	s.live_model_id = 1
	for rival: Rival in s.rivals().list:
		rival.quality = 49.0
	check(Records.is_true(s, "best_model"), "a company that tells more than it has changes nothing")
	s.rivals().list[0].quality = 51.0
	check(not Records.is_true(s, "best_model"), "a better company")
	s.rivals().list[0].is_closed = true
	check(Records.is_true(s, "best_model"), "a closed company does not count")


func test_an_event_gives_a_record_at_once() -> void:
	var s: GameState = _state()
	for time: int in 10:
		equal(s.records().done.has("often_dark"), false, "not yet: %d" % time)
		s.records().mail(s, {"type": "breaker_tripped"})
	equal(s.records().done, ["lights_out", "often_dark"], "ten trips")
	s.records().mail(s, {"type": "ending", "ending": "challenge_lost"})
	check(not s.records().done.has("front_page"), "a challenge that is lost")
	s.records().mail(s, {"type": "ending", "ending": "challenge_won"})
	check(s.records().done.has("challenge"), "a challenge that is won")


func test_a_free_game_gives_no_record() -> void:
	var setup: GameSetup = GameSetup.new()
	setup.kind = GameSetup.SANDBOX
	setup.cash = 1e7
	var s: GameState = GameState.create(Catalog.new(), 7, null, null, setup)
	s.records().step(s)
	s.records().mail(s, {"type": "breaker_tripped"})
	equal(s.records().done, [], "none")


func test_the_records_are_in_the_save() -> void:
	var s: GameState = _state()
	s.records().done = ["hot"]
	s.records().counts = {"breaker_tripped": 4}
	var next: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(next.records().to_dict(), s.records().to_dict(), "the same")
	next.records().read({"done": ["boat", 4, "hot"], "counts": {"boat": 3, "breaker_tripped": -1}}, next)
	equal(next.records().to_dict(), s.records().to_dict(), "a bad save changes nothing")


func test_the_file_keeps_the_first_date() -> void:
	DirAccess.remove_absolute(FOLDER.path_join(RecordStore.FILE))
	var store: RecordStore = RecordStore.open(FOLDER)
	check(store.dates.is_empty(), "no file")
	check(store.add(["hot", "dust"], "2026-01-01"), "written")
	check(store.add(["hot", "gift"], "2026-02-02"), "written again")
	equal(RecordStore.open(FOLDER).dates, {"hot": "2026-01-01", "dust": "2026-01-01", "gift": "2026-02-02"} as Dictionary[String, String], "the file")
	var file: FileAccess = FileAccess.open(FOLDER.path_join(RecordStore.FILE), FileAccess.WRITE)
	file.store_string("no json")
	file.close()
	check(RecordStore.open(FOLDER).dates.is_empty(), "a bad file")
	DirAccess.remove_absolute(FOLDER.path_join(RecordStore.FILE))
	DirAccess.remove_absolute(FOLDER)


func _state() -> GameState:
	return GameState.create(Catalog.new(), 7)
