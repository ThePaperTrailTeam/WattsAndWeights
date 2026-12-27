extends TestCase
## Checks the shape of the text files. It does not check the words.

const EVENTS_FILE: String = "res://data/text/events.json"
const CHAT_FILE: String = "res://data/text/chat.json"
## The simulation sends these fields with each event. `main.gd` adds the name of a goal and of a company. It
## takes the text of `hall_tripped`, `hall_cut`, and `hall_back` for the events of the hall.
const EVENT_FIELDS: Dictionary = {
	"training_done": ["name", "quality"],
	"breaker_tripped": ["watts", "limit"],
	"supply_overload": ["machine", "watts", "capacity"],
	"first_dollar": ["name"],
	"cash_negative": ["cash"],
	"delivery": ["count", "names"],
	"goal_done": ["name"],
	"record": ["name"],
	"line_out": ["provider", "hours", "until"],
	"line_second": ["provider", "hours", "until", "second"],
	"line_back": ["provider"],
	"line_changed": ["provider", "users"],
	"second_ready": ["provider"],
	"second_ended": ["provider"],
	"office_offer": [],
	"hall_offer": [],
	"loan_offer": [],
	"loan_late": ["payment", "fee", "times", "until"],
	"loan_done": ["cost"],
	"copies_here": ["name", "count"],
	"office_tripped": ["place", "watts", "limit"],
	"power_cut": ["hours", "until"],
	"power_back": [],
	"hall_tripped": ["place", "watts", "limit"],
	"hall_cut": ["hours", "until"],
	"hall_back": [],
	"ups_empty": ["rack"],
	"pc_fault": ["machine", "part"],
	"used_fault": ["machine", "part", "hours"],
	"pc_fixed": ["machine", "part", "person"],
	"contract_offer": ["company", "users", "quality"],
	"contract_down": ["company", "free"],
	"contract_penalty": ["company", "cost"],
	"contract_left": ["company"],
	"contract_done": ["company"],
	"api_slow": ["part"],
	"power_line_cut": ["hours", "until"],
	"generator_on": [],
	"generator_test": ["cost"],
	"driver_letter": ["cards", "cost"],
	"power_work_done": ["name"],
	"water_leak": ["hours", "until", "cost"],
	"leak_fixed": [],
	"hall_load": ["percent", "kw"],
	"rival_war": ["name", "cost"],
	"rival_copy": ["name", "cost"],
	"rival_letter": ["name", "cost", "until"],
	"rival_won": ["name", "cost"],
	"rival_lost": ["name", "cost"],
	"rival_closed": ["name", "cost"],
	"data_case": ["name", "source", "cost"],
	"world_event": ["name", "text"],
	"world_answer": ["name", "note"],
	"share_offer": ["name", "cash", "percent", "until"],
	"share_goal": ["name"],
	"share_missed": ["name", "until"],
	"share_paid": ["cost"],
	"board_vote": ["name"],
	"rescue_start": ["until"],
	"rescue_done": [],
	"rescue_mom": ["cash"],
	"company_closed": ["cash"],
	"robin_choice": [],
	"ending": [],
	"last_run": ["cost", "until"],
	"test_result": ["name", "score"],
	"test_cheat": ["name", "score"],
	"partner_end": ["name", "cost"],
	"research_done": ["name", "branch"],
	"person_unhappy": ["person", "job", "days"],
	"person_left": ["person", "job"],
	"person_grew": ["person", "job", "skill"],
	"person_offer": ["person", "job", "company", "wage", "until"],
}
const CHAT_RANGES: Array[String] = ["0", "20", "40", "60", "80"]
const REPAIRS_FILE: String = "res://data/text/repairs.json"
const CONTRACTS_FILE: String = "res://data/text/contracts.json"
## The largest number of characters of each text of a customer.
const CONTRACT_TEXTS: Dictionary = {"name": 26, "letter": 420}
const PEOPLE_FILE: String = "res://data/text/people.json"
## The largest number of characters of each text of a person.
const PEOPLE_TEXTS: Dictionary = {"name": 22, "letter": 420, "desk": 120}
const GOALS_FILE: String = "res://data/text/goals.json"
const RACK_FILE: String = "res://data/text/rack.json"
const SYSTEM_FILE: String = "res://data/text/os.json"
## The ids of the plan "Garage Pacing". The rules use the same ids.
const REPAIR_IDS: Array[String] = [
	"dead_memory", "dead_drive", "dead_cooler", "dead_supply", "dead_card",
	"dead_processor", "dead_board", "small_supply", "missing_memory",
	"more_speed", "more_card_memory", "office_to_games",
]
## The largest number of characters of each text of a repair.
const REPAIR_TEXTS: Dictionary = {"customer": 30, "title": 40, "complaint": 420, "thanks": 200}
const GOAL_IDS: Array[String] = [
	"second_pc", "repairs_3", "quality_20", "day_20", "cool_4",
	"day_50", "fast_line", "circuit", "full_shelf", "quality_50", "day_200",
	"office", "first_rack", "first_contract", "first_hire", "team_run", "quality_60", "day_500", "day_1000", "day_2000",
	"hall", "first_server", "first_copies", "server_rack", "first_api", "day_3000", "servers_8", "more_power", "day_5000", "backup_power", "servers_32", "day_10000",
]
## The largest number of characters of each text of a goal.
const GOAL_TEXTS: Dictionary = {"name": 28, "text": 200, "done": 110}
const RENT_NOTES: int = 6
const RENT_NOTE_MAX: int = 30


func test_the_events_load_with_no_error() -> void:
	var deck: TextDeck = TextDeck.from_text(FileAccess.get_file_as_string(EVENTS_FILE))
	equal(deck.errors, PackedStringArray(), "errors")


func test_each_event_key_exists() -> void:
	var events: Dictionary = _object(EVENTS_FILE)
	for key: String in EVENT_FIELDS:
		check(events.has(key), "no event %s" % key)
	for key: String in events:
		check(EVENT_FIELDS.has(key), "the simulation does not send %s" % key)


func test_each_field_is_a_field_of_its_key() -> void:
	var events: Dictionary = _object(EVENTS_FILE)
	for key: String in events:
		var entry: Variant = events[key]
		if not entry is Dictionary or not EVENT_FIELDS.has(key):
			continue
		for text: String in _texts(entry):
			for field: String in _fields(text):
				check(field in EVENT_FIELDS[key], "%s: unknown field %s in: %s" % [key, field, text])
			check(not "\n" in text, "%s: a newline in: %s" % [key, text])


func test_each_event_draws_a_fact_and_a_joke() -> void:
	var deck: TextDeck = TextDeck.from_text(FileAccess.get_file_as_string(EVENTS_FILE))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	for key: String in EVENT_FIELDS:
		var values: Dictionary = {}
		for field: String in EVENT_FIELDS[key]:
			values[field] = "7"
		equal(deck.draw(key, values, rng).split("\n").size(), 2, "lines of %s" % key)
	equal(deck.errors, PackedStringArray(), "errors")


func test_each_chat_range_has_an_answer() -> void:
	var questions: Variant = _object(CHAT_FILE).get("questions")
	check(questions is Array and not questions.is_empty(), "questions is absent or empty")
	if not questions is Array:
		return
	var ids: Array[String] = []
	for question: Variant in questions:
		if not question is Dictionary:
			check(false, "a question is not an object")
			continue
		var id: Variant = question.get("id")
		check(id is String and id != "" and not id in ids, "id %s is absent or is used twice" % id)
		ids.append(str(id))
		check(question.get("text") is String and question.get("text") != "", "%s: no text" % id)
		var answers: Variant = question.get("answers")
		if not answers is Dictionary:
			check(false, "%s: answers is not an object" % id)
			continue
		for key: String in answers:
			check(key in CHAT_RANGES, "%s: unknown range %s" % [id, key])
		for start: String in CHAT_RANGES:
			var list: Variant = answers.get(start)
			check(list is Array and not list.is_empty() and list.all(_is_text),
					"%s: range %s has no answer, or an answer is not a text" % [id, start])


func test_each_repair_has_its_four_texts() -> void:
	_check_entries(REPAIRS_FILE, REPAIR_IDS, REPAIR_TEXTS)


func test_each_customer_has_a_name_and_a_letter() -> void:
	_check_entries(CONTRACTS_FILE, ContractBook.CUSTOMERS, CONTRACT_TEXTS)


func test_each_person_has_a_name_a_letter_and_a_desk() -> void:
	var keys: Array[String] = []
	for job: String in Staff.all_jobs():
		keys.append_array(Array(Staff.PEOPLE[job], TYPE_STRING, "", null))
	_check_entries(PEOPLE_FILE, keys, PEOPLE_TEXTS)


func test_each_goal_has_its_three_texts() -> void:
	_check_entries(GOALS_FILE, GOAL_IDS, GOAL_TEXTS)


func test_a_pc_that_rents_has_notes() -> void:
	var notes: Array = _list(_object(RACK_FILE).get("rent"))
	check(notes.size() >= RENT_NOTES, "rent has %d notes" % notes.size())
	for note: Variant in notes:
		check(_is_text(note), "a rent note is not a text")
		if note is String:
			check(note.length() <= RENT_NOTE_MAX, "%d characters in the note: %s" % [note.length(), note])


func test_the_new_programs_have_an_empty_text() -> void:
	var empty: Variant = _object(SYSTEM_FILE).get("empty")
	check(empty is Dictionary, "empty is not an object")
	if empty is Dictionary:
		for key: String in ["jobs", "goals"]:
			check(_is_text(empty.get(key)), "no empty text for %s" % key)


## Each id has each text, no text is too long or has a field, and no other id is there.
func _check_entries(path: String, ids: Array[String], limits: Dictionary) -> void:
	var entries: Dictionary = _object(path)
	for id: String in entries:
		check(id in ids, "%s: unknown id %s" % [path, id])
	for id: String in ids:
		var entry: Variant = entries.get(id)
		if not entry is Dictionary:
			check(false, "%s: no entry %s" % [path, id])
			continue
		for key: String in limits:
			var text: Variant = entry.get(key)
			if not _is_text(text):
				check(false, "%s: %s is absent or is not a text" % [id, key])
				continue
			check(text.length() <= limits[key], "%s: %s has %d characters" % [id, key, text.length()])
			check(_fields(text).is_empty(), "%s: a field in %s" % [id, key])


func _is_text(value: Variant) -> bool:
	return value is String and value != ""


## An empty dictionary when the file is absent or is not a JSON object.
func _object(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data is Dictionary, "%s is not a JSON object" % path)
	return data if data is Dictionary else {}


func _texts(entry: Dictionary) -> Array[String]:
	var texts: Array[String] = []
	for value: Variant in [entry.get("fact")] + _list(entry.get("dry")) + _list(entry.get("absurd")):
		if value is String:
			texts.append(value)
	return texts


func _list(value: Variant) -> Array:
	return value if value is Array else []


func _fields(text: String) -> Array[String]:
	var fields: Array[String] = []
	var pattern: RegEx = RegEx.create_from_string("\\{(\\w+)\\}")
	for found: RegExMatch in pattern.search_all(text):
		fields.append(found.get_string(1))
	return fields
