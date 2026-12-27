extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]
## A save that an older version of the game wrote, for each old version of the file. Do not
## make them again with a newer version.
const OLD_SAVE: String = "res://tests/data/save_v%d.json"
const BIG_SEED: int = 9007199254740993
## The values that a save before version 4 does not have.
const NEW_IN_4: Dictionary = {"repair": {}, "repair_day": 0, "repairs_done": 0}
## The internet of an old save after the load. `plan` and `since` are its own.
const NEW_IN_5: Dictionary = {
	"plan": "small", "ordered": "", "has_second": false, "changes_second": false, "out_until": 0, "since": 0,
}


## Counts the times that the store reads the newest save.
class CountingStore extends SaveStore:
	var reads: int = 0

	func _read_state(file: String, parts: Catalog, shop: ItemCatalog) -> GameState:
		reads += int(file == FILE)
		return super(file, parts, shop)

var _folder: String
var _store: SaveStore


func _init() -> void:
	_folder = OS.get_cache_dir().path_join("ww_test_%d_%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	_store = SaveStore.new(_folder)
	_store.lines = _lines()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		remove_folder(_folder)


func test_same_future() -> void:
	var s: GameState = _busy_game(500)
	equal(_store.save(s), "", "save")
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(_store.notice, "", "no notice")
	if loaded == null:
		check(false, "no state")
		return
	equal(loaded.to_dict(), s.to_dict(), "equal after the load")
	equal(loaded.rng.seed, BIG_SEED, "seed")
	for i: int in 500:
		s.step_hour()
		loaded.step_hour()
	equal(loaded.to_dict(), s.to_dict(), "equal after 500 more hours")
	equal(loaded.rng.randi(), s.rng.randi(), "the same next random number")


## An older game sold parts before their launch date. The player keeps each of them.
func test_a_save_keeps_parts_that_are_not_on_sale_yet() -> void:
	var s: GameState = _game()
	_add(s)
	s.inventory.append("gpu")
	equal(s.buy("strong"), "", "buy")
	for part_id: String in ["gpu", "strong", "cpu"]:
		s.catalog.find(part_id).launch = "2030-01-01"
	equal(_store.save(s), "", "save")
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(_store.notice, "", "no notice")
	if loaded == null:
		check(false, "no state")
		return
	equal(loaded.to_dict(), s.to_dict(), "all parts are there")
	for i: int in 48:
		loaded.step_hour()
	equal(loaded.inventory, ["gpu", "strong"] as Array[String], "the order arrives")
	check(not loaded.buy_problem("gpu").is_empty(), "the shop does not sell one more")
	equal(loaded.take_apart(loaded.machines[0].id), "", "the PC comes apart")
	equal(loaded.sell_part("gpu"), "", "the player can sell the part")
	equal(loaded.rent_problem(1), MachineRules._no_machine(loaded, 1), "no machine is left")


## Godot reads about one of three decimal numbers back with a small error.
func test_a_save_keeps_each_bit_of_a_number() -> void:
	var s: GameState = _game()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 100:
		s.cash = rng.randf_range(-1e6, 1e6)
		s.text_memory["x"] = rng.randf()
		_store.save(s)
		var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
		check(loaded != null and loaded.cash == s.cash, "cash %s" % s.cash)
		equal(loaded.text_memory if loaded else {}, s.text_memory, "text memory")


func test_same_result_at_each_speed() -> void:
	var states: Array[Dictionary] = []
	for index: int in [2, 4, 6]:
		var s: GameState = _busy_game(0)
		var clock: SimClock = SimClock.new()
		clock.select(index)
		while s.hour < 600:
			for i: int in mini(clock.advance(1.0 / 60.0), 600 - s.hour):
				s.step_hour()
		states.append(s.to_dict())
	equal(states[1], states[0], "10x is equal to 1x")
	equal(states[2], states[0], "100x is equal to 1x")


func test_a_tripped_breaker_and_warnings_survive() -> void:
	var s: GameState = _game()
	_add(s, 4000.0)
	equal(s.start_training(s.machines[0].id, "Tiny", 0.1, 2.0), "", "start")
	s.step_hour()
	s.cash = -1.0
	s.step_hour()
	check(not s.breaker_on, "tripped")
	_store.save(s)
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.to_dict() if loaded else {}, s.to_dict(), "equal")


func test_events_do_not_come_again_after_a_load() -> void:
	var s: GameState = _game()
	_add(s)
	s.cash = 0.001
	for i: int in 24:
		s.step_hour()
	check(s.cash < 0.0, "negative cash")
	_store.save(s)
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	var events: Array[Dictionary] = []
	loaded.happened.connect(func(event: Dictionary) -> void: events.append(event))
	for i: int in 24:
		loaded.step_hour()
	equal(events.filter(func(event: Dictionary) -> bool: return event["type"] == "cash_negative").size(), 0, "no second cash_negative")


func test_text_memory_is_kept_as_it_is() -> void:
	var s: GameState = _game()
	s.text_memory = {
		"seen": {"a": {"dry": ["one", "two \"quoted\"\n{x}"]}}, "count": 3, "share": 0.1,
		"big": BIG_SEED, "none": null, "yes": true, "f64": "a text", "list": [1, 1.0, [], {}],
	}
	_store.save(s)
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.text_memory if loaded else {}, s.text_memory, "text memory")


func test_a_later_change_does_not_change_a_dict() -> void:
	var s: GameState = _busy_game(10)
	s.text_memory = {"a": [1]}
	var d: Dictionary = s.to_dict()
	var copy: Dictionary = d.duplicate(true)
	s.text_memory["a"].append(2)
	s.inventory.append("gpu")
	s.step_hour()
	equal(d, copy, "the same")


func test_no_save_is_not_a_fault() -> void:
	equal(_store.load_latest(Catalog.new()), null, "no state")
	equal(_store.notice, "", "no notice")


func test_cut_file() -> void:
	var s: GameState = _two_saves()
	var text: String = _read("save.json")
	_write("save.json", text.left(text.length() / 2))
	_expect_backup(s, "cut file")


func test_edited_file() -> void:
	var s: GameState = _two_saves()
	var text: String = _read("save.json")
	check(text.contains("\"hour\":2"), "the file has the hour")
	_write("save.json", text.replace("\"hour\":2", "\"hour\":9"))
	_expect_backup(s, "edited file")


func test_bad_files() -> void:
	var s: GameState = _two_saves()
	for text: String in ["", "[]", "null", "{}", "7", "{\"version\":999}",
			"{\"version\":\"1\"}", "{\"version\":1,\"state\":[],\"sha256\":\"\"}"]:
		_write("save.json", text)
		_expect_backup(s, "file " + text)
	var bytes: FileAccess = FileAccess.open(_folder.path_join("save.json"), FileAccess.WRITE)
	bytes.store_buffer(PackedByteArray([0xff, 0xfe, 0x00, 0x80, 0x7b]))
	bytes.close()
	_expect_backup(s, "bytes that are not text")


func test_two_bad_files_give_null_and_a_notice() -> void:
	_two_saves()
	_write("save.json", "")
	_write("save.bak", "{")
	equal(_store.load_latest(_catalog()), null, "no state")
	check(_store.notice != "", "notice")


## A crash between the two renames leaves no save.json.
func test_a_crash_between_the_renames() -> void:
	var s: GameState = _two_saves()
	DirAccess.rename_absolute(_folder.path_join("save.json"), _folder.path_join("save.tmp"))
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.hour if loaded else -1, 2, "the newest state")
	_write("save.tmp", "{")
	_expect_backup(s, "a cut save.tmp")


## The next save must not write over the only copy of the newest state.
func test_a_save_after_a_crash_keeps_the_newest_state() -> void:
	var s: GameState = _two_saves()
	DirAccess.rename_absolute(_folder.path_join("save.json"), _folder.path_join("save.tmp"))
	s.step_hour()
	equal(_store.save(s), "", "save")
	_write("save.json", "")
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.hour if loaded else -1, 2, "the backup is the state from before the crash")


## A state that cannot load again must not push out a good save.
func test_a_state_that_is_not_valid_is_not_saved() -> void:
	var s: GameState = _two_saves()
	s.cash = NAN
	check(_store.save(s) != "", "reason")
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.hour if loaded else -1, 2, "the newest good state")
	equal(_store.notice, "", "no notice")


func test_a_bad_file_does_not_replace_a_good_backup() -> void:
	var s: GameState = _two_saves()
	_write("save.json", "{")
	s.step_hour()
	equal(_store.save(s), "", "save")
	equal(_read("save.bad"), "{", "the bad file is kept")
	_write("save.json", "{")
	_expect_backup(s, "the good backup is still there")


## The game saves while the player plays, so a save must be quick.
func test_a_save_does_not_read_its_own_last_file_again() -> void:
	var store: CountingStore = CountingStore.new(_folder)
	var s: GameState = _game()
	for i: int in 3:
		s.step_hour()
		equal(store.save(s), "", "save")
	equal(store.reads, 0, "no read")
	_write("save.json", _read("save.json").replace("\"hour\":3", "\"hour\":9"))
	equal(store.save(s), "", "save")
	equal(store.reads, 1, "it reads a file that changed")
	check(_read("save.bad").contains("\"hour\":9"), "the changed file is kept as a bad file")
	_write("save.json", "")
	var loaded: GameState = store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.hour if loaded else -1, 2, "the backup is still the good one")


## The two parts of a save are for two frames. The game can go on between them.
func test_a_save_in_two_parts() -> void:
	var s: GameState = _game()
	s.step_hour()
	check(not _store.is_prepared(), "nothing waits")
	_store.prepare(s)
	check(_store.is_prepared(), "the first part is ready")
	check(not FileAccess.file_exists(_folder.path_join("save.json")), "no file yet")
	s.step_hour()
	equal(_store.finish(s), "", "the second part")
	check(not _store.is_prepared(), "nothing waits after it")
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.hour if loaded else -1, 1, "the state of the first part")
	_store.prepare(s)
	s.step_hour()
	equal(_store.save(s), "", "a full save")
	check(not _store.is_prepared(), "it takes the place of the save that waits")
	loaded = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.hour if loaded else -1, 3, "the newest state")


## A player can open an old version of the game with a save of a new version.
func test_a_save_of_a_newer_version_is_not_lost() -> void:
	_write("save.json", "{\"version\":999}")
	equal(_store.load_latest(_catalog()), null, "no state")
	check(_store.notice.contains("newer"), "says why: " + _store.notice)
	_store.save(_game())
	equal(_read("save.bad"), "{\"version\":999}", "the newer save is kept")


func test_a_folder_that_cannot_exist_gives_a_reason() -> void:
	_write("file", "x")
	var store: SaveStore = SaveStore.new(_folder.path_join("file/saves"))
	# Godot prints an error of its own, which is correct here.
	Engine.print_error_messages = false
	var reason: String = store.save(_game())
	Engine.print_error_messages = true
	check(reason != "", "reason")


func test_from_dict_accepts_its_own_data() -> void:
	var s: GameState = _busy_game(300)
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(again.to_dict() if again else {}, s.to_dict(), "equal")


## Each change makes one value wrong. A path has the keys to that value.
func test_bad_values() -> void:
	var s: GameState = _busy_game(300)
	var changes: Array[Array] = [
		[["cash"], "a lot"], [["cash"], NAN], [["cash"], null], [["hour"], -1], [["hour"], 1.5],
		[["hour"], 1e18], [["price"], 0.0], [["price"], INF], [["users"], -1.0],
		[["seed"], "abc"], [["seed"], 7], [["rng_state"], ""],
		[["seed"], "99999999999999999999"],
		[["orders"], "gpu"], [["orders"], [7]], [["orders", 0, "part_id"], "toaster"],
		[["orders", 0, "part_id"], null], [["orders", 0, "hour"], 1.5],
		[["orders", 0, "hour"], s.hour], [["orders", 0, "hour"], s.next_delivery_hour() + 24],
		[["orders", 0, "hour"], s.next_delivery_hour() + 1],
		[["ledger"], {}], [["ledger"], [7]], [["ledger", 0, "day"], -1],
		[["ledger", 0, "day"], 1], [["ledger", -1, "day"], s.hour / 24 + 1],
		[["ledger", 0, "electricity"], NAN], [["ledger", 0, "electricity"], "x"],
		[["ledger", 0, "candy"], 1.0],
		[["items"], "desk"], [["items"], ["desk"]], [["items", 0, "id"], 7],
		[["items", 0, "price"], -1.0], [["items", 0, "price"], NAN], [["items", 0, "name"], null],
		[["items", 0, "id"], "desk"], [["active"], []], [["active"], {}],
		[["active"], {"scheme": 7}],
		[["repair"], []], [["repair"], {"id": "x"}], [["repair", "parts", 0], "toaster"],
		[["repair", "dead"], ["toaster"]], [["repair", "open"], ["hat"]], [["repair", "pay"], NAN],
		[["repair_day"], s.hour / 24 + 1], [["repair_day"], 1.5], [["repairs_done"], -1],
		[["bills"], -1], [["bills"], "x"], [["story"], -1], [["story"], 13], [["mailbox"], []], [["mailbox", "mails"], {}],
		[["mailbox", "rng_state"], 5], [["mailbox", "next_id"], 1],
		[["mailbox", "mails", 0, "id"], 0], [["mailbox", "mails", 1, "id"], 1],
		[["mailbox", "mails", 0, "key"], 7], [["mailbox", "mails", 0, "values"], []],
		[["mailbox", "mails", 0, "values"], {"cash": 1.5}],
		[["mailbox", "mails", 0, "values"], {"cash": null}],
		[["mailbox", "mails", 0, "hour"], s.hour + 1], [["mailbox", "mails", 0, "is_read"], 1],
		[["mailbox", "mails", 0, "variant"], 1000],
		[["inventory"], ["toaster"]], [["inventory"], "gpu"], [["inventory"], [7]],
		[["machines"], {}], [["machines"], [7]], [["machines", 0, "parts"], ["toaster"]],
		[["machines", 0, "parts"], ["gpu"]], [["machines", 0, "job"], 9],
		[["machines", 1, "job"], 0], [["machines", 0, "is_on"], "yes"],
		[["machines", 0, "id"], 0], [["machines", 0, "id"], s.machines[1].id],
		[["machines", 0, "name"], 3], [["models", 0, "quality"], 101.0],
		[["models", 0, "params_b"], 0.0], [["models", 0, "params_b"], 50.0],
		[["runs", 0, "machines"], [77]], [["runs", 0, "machines"], []], [["runs", 0, "machines"], ["one"]], [["runs", 0, "total_hours"], 0.0],
		[["runs", 0, "done_hours"], -1.0], [["runs", 0, "model"], null], [["runs"], []],
		[["live_model_id"], 77], [["live_model_id"], 0], [["breaker_on"], false],
		[["breaker_on"], 1], [["next_id"], 1], [["text_memory"], []],
		[["earned"], "x"], [["can_warn"], null],
		[["sites"], {}], [["sites"], [{"id": "moon", "breaker_on": true, "racks": []}]],
		[["machines", 0, "site"], "office"], [["machines", 0, "rack"], 1], [["machines", 0, "slot"], 1],
		[["internet"], []], [["internet"], {"plan": "small"}], [["internet", "since"], s.hour + 1],
	]
	for change: Array in changes:
		var d: Dictionary = s.to_dict()
		var path: Array = change[0]
		var place: Variant = d
		for key: Variant in path.slice(0, -1):
			place = place[key]
		place[path[-1]] = change[1]
		equal(GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans), null, "%s = %s" % change)
	for key: String in s.to_dict():
		if key in ["bills", "goals_done", "plans", "copy_orders", "api", "bank", "shifts"] or _new_areas(s).has(key):
			# The first saves of version 3 do not have the bills, no save before version 4 has the
			# goals, and a damaged list of plans, API, bank, or shifts must not take the whole save with it. An area reads what it can.
			continue
		var d: Dictionary = s.to_dict()
		d.erase(key)
		equal(GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans), null, "without " + key)
	equal(GameState.from_dict({}, s.catalog), null, "empty")
	equal(GameState.from_dict(s.to_dict(), Catalog.new()), null, "no part is known")


func test_a_save_with_too_many_machines_is_not_valid() -> void:
	var s: GameState = _game()
	for i: int in 8:
		_add(s)
	var d: Dictionary = s.to_dict()
	check(GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans) != null, "eight machines")
	var more: Dictionary = d["machines"][0].duplicate(true)
	more["id"] = d["next_id"]
	d["next_id"] += 1
	d["machines"].append(more)
	equal(GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans), null, "nine machines")


func test_a_save_of_version_1_loses_nothing() -> void:
	var s: GameState = _load_old(1)
	if s == null:
		return
	equal(_store.notice, "", "no notice")
	equal(s.hour, 1205, "hour")
	near(s.cash, 392.6498, 0.0001, "cash")
	near(s.users, 61.5235, 0.0001, "users")
	equal(s.inventory, ["gpu", "gpu_2", "memory"] as Array[String], "the free parts")
	equal(s.machines.map(func(m: Machine) -> String: return m.name), ["Kevin", "The Heater"],
			"machines")
	equal(s.machines[0].job, Machine.Job.SERVE, "one machine serves")
	equal(s.machines[1].job, Machine.Job.TRAIN, "one machine trains")
	equal(s.find_run(s.machines[1].id).done_hours, 333.0, "its run")
	equal(s.models.map(func(m: AiModel) -> String: return m.name), ["Parrot 0.1", "Parrot 0.2"],
			"models")
	equal(s.live_model().name, "Parrot 0.2", "the model on sale")
	check(s.text_memory["seen"].has("training_done"), "the texts that the player saw")
	equal(s.orders.size(), 0, "no order")
	equal(s.ledger.days().size(), 0, "an empty ledger")
	# All other values are the values of the file, bit for bit.
	var old: Dictionary = JSON.parse_string(_old(1))
	var want: Dictionary = _store._decode(old["state"])
	want["orders"] = []
	want["ledger"] = []
	want["items"] = []
	want["active"] = ItemCatalog.STANDARD_LOOKS
	# The story starts with the newest mail that is due on day 51.
	equal(s.mailbox.mails().map(func(m: Dictionary) -> String: return m["key"]), ["line_gift", "story_04"],
			"the line, and one mail of the story")
	want["story"] = 4
	want["bills"] = 0
	want["mailbox"] = s.mailbox.to_dict()
	want.merge(NEW_IN_4)
	want["goals_done"] = ["second_pc", "quality_20", "fast_line"]
	want["internet"] = NEW_IN_5.merged({"plan": "large", "since": s.hour}, true)
	_add_places(want, s)
	equal(s.to_dict(), want, "all values")


func test_a_game_of_version_1_continues() -> void:
	var s: GameState = _load_old(1)
	if s == null:
		return
	for i: int in 48:
		s.step_hour()
	equal(s.inventory.size(), 3, "nothing arrives two times")
	near(s.find_run(s.machines[1].id).done_hours, 381.0, 0.0001, "the run continues")
	equal(s.buy("gpu"), "", "buy")
	equal(_store.save(s), "", "save")
	var again: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(again.to_dict() if again else {}, s.to_dict(), "the new save")


func test_the_first_save_keeps_the_old_save() -> void:
	for version: int in [1, 2, 3, 4, 5, 6]:
		var s: GameState = _load_old(version)
		if s == null:
			return
		var copy: String = "save.v%d.bak" % version
		for i: int in 3:
			s.step_hour()
			equal(_store.save(s), "", "save")
			equal(_read(copy), _old(version), "%s after save %d" % [copy, i + 1])
		for file: String in ["save.json", "save.bak"]:
			var saved: Dictionary = JSON.parse_string(_read(file))
			equal(saved["version"], 7, file)


## The newest save is damaged, so the only good save of the old version is the backup.
func test_an_old_backup_is_also_kept() -> void:
	for version: int in [1, 2, 3, 4, 5, 6]:
		_write("save.bak", _old(version))
		_write("save.json", "{")
		var s: GameState = _store.load_latest(_old_catalog(), _old_items())
		check(s != null, "the backup of version %d" % version)
		if s == null:
			return
		for i: int in 3:
			equal(_store.save(s), "", "save")
		equal(_read("save.v%d.bak" % version), _old(version), "the old save stays")


func test_a_damaged_copy_of_an_old_save_is_written_again() -> void:
	for version: int in [1, 2, 3, 4, 5, 6]:
		var s: GameState = _load_old(version)
		_write("save.v%d.bak" % version, "{")
		equal(_store.save(s), "", "save")
		equal(_read("save.v%d.bak" % version), _old(version), "a good copy")


func test_a_save_of_version_2_loses_nothing() -> void:
	var s: GameState = _load_old(2)
	if s == null:
		return
	equal(_store.notice, "", "no notice")
	equal(s.hour, 1261, "hour")
	equal(s.machines.map(func(m: Machine) -> String: return m.name),
			["Kevin", "The Heater", "Spare"], "machines")
	equal(s.ordered_count("psu"), 1, "a part on the way")
	near(s.ledger.day_total(52, "sales"), 19.98, 1e-9, "the ledger")
	equal(s.items, [] as Array[String], "no item")
	equal(s.mailbox.mails().map(func(m: Dictionary) -> String: return m["key"]), ["line_gift", "story_04"],
			"the line, and the newest mail that is due")
	var old: Dictionary = JSON.parse_string(_old(2))
	var want: Dictionary = _store._decode(old["state"])
	want["items"] = []
	want["active"] = ItemCatalog.STANDARD_LOOKS
	want["story"] = 4
	want["bills"] = 0
	want["mailbox"] = s.mailbox.to_dict()
	want.merge(NEW_IN_4)
	want["goals_done"] = ["second_pc", "quality_20", "fast_line"]
	want["internet"] = NEW_IN_5.merged({"plan": "large", "since": s.hour}, true)
	_add_places(want, s)
	equal(s.to_dict(), want, "all values")
	TestParts.no_events(s)
	while s.hour < 69 * 24:
		s.step_hour()
	equal(s.mailbox.mails().map(func(m: Dictionary) -> String: return m["key"]),
			["line_gift", "story_04", "power_bill", "story_05"], "the mails after this")
	equal(s.mailbox.mails()[-1]["hour"], 69 * 24, "the story is on time")


## The garage of this save is full.
func test_a_save_of_version_3_loses_nothing() -> void:
	var s: GameState = _load_old(3)
	if s == null:
		return
	equal(_store.notice, "", "no notice")
	equal([s.hour, s.machines.size(), s.ordered_count("gpu_2")], [800, 8, 1], "the game")
	equal(s.items, ["desk_plant", "scheme_teal", "garage_switch"] as Array[String], "the items, and a switch")
	var old: Dictionary = JSON.parse_string(_old(3))
	var want: Dictionary = _store._decode(old["state"])
	want.merge(NEW_IN_4)
	want["goals_done"] = ["second_pc", "cool_4", "fast_line", "full_shelf"]
	want["internet"] = NEW_IN_5.merged({"plan": "large", "since": 800}, true)
	want["items"].append({"id": "garage_switch", "name": "Switch", "price": 0.0})
	want["mailbox"] = s.mailbox.to_dict()
	_add_places(want, s)
	equal(s.to_dict(), want, "all values")
	for i: int in 48:
		s.step_hour()
	check(s.mailbox.mails().all(func(m: Dictionary) -> bool: return not m["key"].begins_with("goal")),
			"no mail for a goal that was already done")


## Eight PCs have 238 users in this save. The basic line and the router are too small for them. The
## PCs of today serve fewer users than the PCs of version 4, but the line and the ports are no limit.
func test_a_save_of_version_4_stays_a_good_game() -> void:
	var s: GameState = _load_old(4)
	if s == null:
		return
	equal(_store.notice, "", "no notice")
	var old: Dictionary = JSON.parse_string(_old(4))
	var want: Dictionary = _store._decode(old["state"])
	want["internet"] = NEW_IN_5.merged({"plan": "large", "since": s.hour}, true)
	want["items"].append({"id": "garage_switch", "name": "Switch", "price": 0.0})
	want["goals_done"].append("fast_line")
	want["mailbox"] = s.mailbox.to_dict()
	_add_places(want, s)
	equal(s.to_dict(), want, "all values")
	var users: float = s.users
	near(users, 238.183, 0.001, "the users")
	near(s.paying_users(), minf(users, s.capacity()), 1e-9, "the line carries all that the PCs serve")
	check(s.paying_users() > 0.75 * users, "most of them pay: %s" % s.paying_users())
	equal([s.ports_used(), s.ports()], [8, 10], "each PC has a port")
	var gifts: Array = s.mailbox.mails().filter(
			func(m: Dictionary) -> bool: return m["key"].begins_with("line_"))
	equal(gifts.map(func(m: Dictionary) -> String: return m["key"]), ["line_gift_switch"], "one mail")
	TestParts.no_events(s)
	for i: int in 29 * 24:
		s.step_hour()
	check(s.user_limit() != "line", "the line is no limit after 29 days")
	near(s.users, minf(s.target_users(), s.capacity()), 1.0, "the users after 29 days")
	check(s.daily_profit() > 0.0, "the garage makes money: %s" % s.daily_profit())
	equal(_store.save(s), "", "save")
	var again: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(again.to_dict() if again else {}, s.to_dict(), "the new save")


func test_a_save_of_version_5_loses_nothing() -> void:
	var s: GameState = _load_old(5)
	if s == null:
		return
	equal(_store.notice, "", "no notice")
	var old: Dictionary = JSON.parse_string(_old(5))
	var want: Dictionary = _store._decode(old["state"])
	_add_places(want, s)
	equal(s.to_dict(), want, "all values")
	check(not s.has_office(), "an old save has only the garage")
	equal(s.machines_in(Site.GARAGE).size(), s.machines.size(), "each PC stands in the garage")


## This save has an office with a run of two PCs, a contract, a technician, and a dead part.
func test_a_save_of_version_6_loses_nothing() -> void:
	var s: GameState = _load_old(6)
	if s == null:
		return
	equal(_store.notice, "", "no notice")
	var old: Dictionary = JSON.parse_string(_old(6))
	var want: Dictionary = _store._decode(old["state"])
	want.merge({"hall_offered": false, "plans": [], "copy_orders": [], "api": ApiDesk.new().to_dict(), "bank": Bank.new().to_dict(), "shifts": []})
	want.merge(_new_areas(s))
	_add_recipes(want)
	_add_moods(want)
	equal(s.to_dict(), want, "all values")
	check(s.has_office() and not s.has_hall(), "an office and no hall")
	equal(s.machines_in(Site.OFFICE).size(), 8, "the PCs in the racks")
	for i: int in 24 * 30:
		s.step_hour()
	equal(s.open_hall(), "", "the hall can open")
	equal(_store.save(s), "", "save")
	var again: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(again.to_dict() if again else {}, s.to_dict(), "the new save")


func test_a_new_game_has_no_copy_of_an_old_save() -> void:
	_two_saves()
	for file: String in DirAccess.get_files_at(_folder):
		check(not file.begins_with("save.v"), file)


## An edited file of version 1 must not load.
func test_a_damaged_save_of_version_1_does_not_load() -> void:
	var old: String = _old(1)
	_write("save.json", old.replace("\"hour\":1205", "\"hour\":1206"))
	equal(_store.load_latest(_old_catalog(), _old_items()), null, "no state")
	check(_store.notice.contains("damaged"), "says why: " + _store.notice)


## Both files are good here, so the only thing to say is the item.
func test_the_notice_names_an_item_that_does_not_exist_any_more() -> void:
	var s: GameState = _two_saves()
	s.buy_item("desk")
	equal(_store.save(s), "", "save")
	var loaded: GameState = _store.load_latest(s.catalog, ItemCatalog.new())
	near(loaded.cash if loaded else 0.0, s.cash + 2.2, 1e-9, "the price comes back")
	check(_store.notice.contains("Desk") and _store.notice.contains("2.20"), _store.notice)
	_store.save(s)
	_write("save.json", "{")
	_store.load_latest(s.catalog, ItemCatalog.new())
	check(_store.notice.contains("backup") and _store.notice.contains("Desk"),
			"both facts: " + _store.notice)


## The values that a save before version 6 does not have.
func _add_places(want: Dictionary, s: GameState) -> void:
	want.merge(_new_areas(s))
	want["sites"] = []
	want["office_offered"] = false
	want["hall_offered"] = false
	want.merge({"contracts": [], "next_offer": 0, "offer_count": 0, "staff": [], "left_count": 0, "plans": [], "copy_orders": [], "api": ApiDesk.new().to_dict(), "bank": Bank.new().to_dict(), "shifts": []})
	for machine: Dictionary in want["machines"]:
		machine.merge({"site": "garage", "rack": 0, "slot": 0, "dead": ""})
	for run: Dictionary in want["runs"]:
		run["machines"] = [run["machine_id"]]
		run.erase("machine_id")
	_add_recipes(want)


## A model from before the recipes is a usual one.
func _add_recipes(want: Dictionary) -> void:
	var models: Array = want["models"] + want["runs"].map(func(run: Dictionary) -> Dictionary: return run["model"])
	for model: Dictionary in models:
		model.merge({"recipe": Recipe.new().to_dict(), "scores": {}, "text_quality": 1.0, "tuned": 0, "copies": 0, "card": ModelCard.new().to_dict()})


## A person from before the moods has the usual skill and mood, and the wage of the old rules.
func _add_moods(want: Dictionary) -> void:
	for one: Dictionary in want["staff"]:
		one.merge({
			"skill": Staff.USUAL_SKILL, "grown": one["since"], "mood": Staff.START_MOOD, "wage": Staff.WAGES[one["job"]], "warned": 0})


func _old(version: int) -> String:
	return FileAccess.get_file_as_string(OLD_SAVE % version)


## The game of an old save. The test fails if it does not load.
func _load_old(version: int) -> GameState:
	_write("save.json", _old(version))
	var s: GameState = _store.load_latest(_old_catalog(), _old_items())
	check(s != null, "the save of version %d loads" % version)
	return s


## The items of the old saves, and the switch that a full garage needs.
func _old_items() -> ItemCatalog:
	return ItemCatalog.from_text(JSON.stringify([
		{"id": "desk_plant", "kind": "desk", "name": "Plant", "price": 1},
		{"id": "scheme_teal", "kind": "scheme", "name": "Teal", "price": 1},
		{"id": "garage_fan", "kind": "garage", "name": "Fan", "price": 1, "room_cut": 0.1, "watts": 50},
		{"id": "garage_switch", "kind": "garage", "name": "Switch", "price": 60, "ports": 8},
	]))


## The first line is too small for each old save that has a model on sale.
func _lines() -> LineCatalog:
	return LineCatalog.from_text(JSON.stringify([
		TestLines.line("small", {"mbit": 5.0, "fee": 36.0, "outage_days": 10, "outage_low": 3, "outage_high": 9}),
		TestLines.line("large", {"mbit": 100.0, "fee": 72.0}), TestLines.second(),
	]))


## The parts of the old saves.
func _old_catalog() -> Catalog:
	var c: Catalog = Catalog.new()
	for type: String in TYPES:
		c.add(TestParts.make(type, {"launch": "2019-01-01", "price": 33.3}))
	c.add(TestParts.make("gpu", {"id": "gpu_2", "launch": "2019-01-01", "price": 55.5}))
	c.add(TestParts.rack_case())
	return c


## Saves hour 1, then hour 2.
func test_a_save_with_a_part_of_an_absent_mod_waits_for_it() -> void:
	var s: GameState = _two_saves()
	s.catalog.add(TestParts.make("gpu", {"id": "toaster_9000"}))
	s.inventory.append("toaster_9000")
	equal(_store.save(s), "", "save")
	var less: Catalog = Catalog.new()
	for part: Part in s.catalog.all():
		if part.id != "toaster_9000":
			less.add(part)
	equal(_store.load_latest(less, s.item_catalog), null, "not the older backup")
	equal(_store.lost_part, "toaster_9000", "the part")
	check(_store.notice.contains("toaster_9000") and _store.notice.contains("mod"), _store.notice)
	check(_store.load_latest(s.catalog, s.item_catalog) != null, "the mod is back")
	equal(_store.lost_part, "", "no lost part")


func _two_saves() -> GameState:
	var s: GameState = _game()
	s.step_hour()
	equal(_store.save(s), "", "first save")
	s.step_hour()
	equal(_store.save(s), "", "second save")
	return s


func _expect_backup(s: GameState, message: String) -> void:
	var loaded: GameState = _store.load_latest(s.catalog, s.item_catalog)
	equal(loaded.hour if loaded else -1, 1, message + ": the older state")
	check(_store.notice != "", message + ": notice")


func _read(file: String) -> String:
	return FileAccess.get_file_as_string(_folder.path_join(file))


func _write(file: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	var out: FileAccess = FileAccess.open(_folder.path_join(file), FileAccess.WRITE)
	out.store_string(text)
	out.close()


## One machine serves, one machine trains, one part is free, and two parts are on the way.
func _busy_game(hours: int) -> GameState:
	var s: GameState = _game()
	_add(s)
	_add(s)
	s.start_training(s.machines[0].id, "First", 0.1, 0.3)
	while s.models.is_empty():
		s.step_hour()
	equal(s.release(s.models[0].id), "", "release")
	equal(s.serve(s.machines[0].id), "", "serve")
	equal(s.start_training(s.machines[1].id, "Second", 0.123, 7.7), "", "train")
	s.set_price(7.3)
	s.inventory.append("gpu")
	equal(s.buy_item("contrast"), "", "buy an item")
	equal(s.buy_item("desk"), "", "buy an item")
	equal(s.use_item("contrast"), "", "use an item")
	s.repair = RepairJob.from_dict({
		"id": "a", "parts": TYPES, "dead": ["memory"], "open": ["memory"], "min_tflops": 1.3,
		"min_vram_gb": 6, "pay": 99.5,
	})
	for i: int in hours:
		s.step_hour()
	equal(s.buy("gpu"), "", "buy")
	equal(s.buy("strong"), "", "buy")
	return s


func _game() -> GameState:
	return GameState.create(_catalog(), BIG_SEED, ItemCatalog.from_text(
			'[{"id":"contrast","kind":"scheme","name":"Contrast","price":1.1},'
			+ '{"id":"desk","kind":"desk","name":"Desk","price":2.2,"value":"room_heat","amount":-0.02}]'), _lines())


func _catalog() -> Catalog:
	var c: Catalog = Catalog.new()
	for type: String in TYPES:
		c.add(TestParts.make(type, {"launch": "2019-01-01", "price": 33.3}))
	c.add(TestParts.make("gpu", {"id": "strong", "launch": "2019-01-01", "watts": 4000}))
	c.add(TestParts.make("psu", {"id": "large", "launch": "2019-01-01", "capacity_w": 9000}))
	return c


## Adds a machine. More than 1,000 card watts gives it the strong card.
func _add(s: GameState, card_watts: float = 120.0) -> void:
	var b: PcBuild = PcBuild.new()
	for type: String in TYPES:
		var id: String = type
		if card_watts > 1000.0:
			id = {"gpu": "strong", "psu": "large"}.get(type, type)
		s.inventory.append(id)
		equal(b.place(s.catalog.find(id)), null, "place " + id)
	equal(s.assemble(b, "Rig %d" % (s.machines.size() + 1)), "", "assemble")


## The list of the slots reads a save in short, with no parts.
func test_a_short_look_at_a_save() -> void:
	equal([_store.look(), _store.notice, _store.has_files()], [{}, "", false], "no save is not a fault")
	var s: GameState = _busy_game(10)
	equal(_store.save(s), "", "save")
	var seen: Dictionary = _store.look()
	equal([seen["hour"], seen["cash"], seen["pcs"]], [s.hour, s.cash, s.machines.size()], "its values")
	check(absf(seen["saved_at"] - Time.get_unix_time_from_system()) < 60.0, "the time of the computer")
	equal(_store.load_latest(s.catalog, s.item_catalog).to_dict(), s.to_dict(), "the time is not in the state")
	_write("save.json", FileAccess.get_file_as_string(OLD_SAVE % 1))
	seen = _store.look()
	check(seen["hour"] > 0 and seen["saved_at"] > 0, "an older file has the time of its file")
	_write("save.json", "{\"version\":999}")
	_store.look()
	check(_store.notice.contains("newer version"), _store.notice)


## The data that each area gets in a save from before it.
func _new_areas(s: GameState) -> Dictionary:
	var data: Dictionary = {}
	for area: GameArea in GameArea.all():
		area.read({}, s)
		data[area.key()] = area.to_dict()
	return data
