extends TestCase
## Checks the shape, the fields, and the lengths of the texts of Shutters 99.
## It does not check the words.

const FOLDER: String = "res://data/text/"
const STORY_COUNT: int = 12
## The mail keys that have fields, and the fields that the simulation sends.
const MAIL_FIELDS: Dictionary = {
	"first_dollar": ["name"],
	"power_bill": ["month", "kwh", "amount"],
	"cash_low": ["cash"],
	"breaker": ["watts", "limit"],
	"item": ["item"],
	"line_out": ["provider", "hours", "until"],
	"power_cut": ["hours", "until"],
	"hall_cut": ["hours", "until"],
	"hall_load": ["percent", "kw"],
	"water_leak": ["hours", "until", "cost"],
	"generator_test": ["cost"],
	"driver_letter": ["cards", "cost"],
	"line_start": ["provider", "users"],
	"line_gift": ["provider", "users"],
	"line_gift_switch": ["provider", "users"],
	"new_card": ["names", "price"],
	"office_offer": ["price", "rent"],
	"office_open": [],
	"hall_offer": ["price", "rent"],
	"hall_open": [],
	"loan_offer": ["most", "rate", "months"],
	"loan_late": ["payment", "fee", "until"],
	"rival_letter": ["name", "cost", "until"],
	"share_offer_aunt": ["cash", "percent", "until"],
	"share_offer_angel": ["cash", "percent", "until"],
	"share_offer_seed": ["cash", "percent", "until"],
	"share_offer_growth": ["cash", "percent", "until"],
	"share_offer_fund": ["cash", "percent", "until"],
	"share_offer_hard": ["cash", "percent", "until"],
	"share_goal": ["name"],
	"share_missed": ["name", "until"],
	"share_warning": ["name", "until"],
	"board_vote": ["name"],
	"rescue_start": ["until"],
	"rescue_garage": ["until"],
	"rescue_mom": ["cash"],
	"data_case": ["name", "source", "cost"],
	"test_cheat": ["name", "score"],
	"person_unhappy": ["job", "days"],
	"person_left": ["job"],
	"person_offer": ["job", "company", "wage", "until"],
}
const MAIL_VERSIONS: int = 4
## These mails come one time in a game, so one version is enough.
const ONE_TIME: Array[String] = ["office_offer", "office_open", "hall_offer", "hall_open", "loan_offer", "board_vote", "rescue_mom",
	"share_offer_aunt", "share_offer_angel", "share_offer_seed", "share_offer_growth", "share_offer_fund", "share_offer_hard"]
const SUBJECT_MAX: int = 48
const BODY_MAX: int = 600
const NEWS_COUNT: int = 80
const HEADLINE_MAX: int = 70
## The news about the rivals, and the longest text for each field of them.
const RIVAL_KINDS: Array[String] = ["release", "trouble", "closed", "war", "copy", "partner"]
const RIVAL_FIELDS: Dictionary[String, String] = {"company": "Lantern Research", "model": "Omni Helper 10", "quality": "104"}
const NEWS_TEXT_MAX: int = 240
const ITEM_IDS: Array[String] = [
	"scheme_condiment", "scheme_teal", "scheme_contrast",
	"wall_open", "wall_brick", "wall_hill", "wall_gpu",
	"cursor_big", "cursor_screwdriver", "saver_slats", "saver_loss",
	"desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor",
	"prog_sell", "prog_power", "prog_news",
	"joke_memory", "joke_registry", "joke_toolbar",
	"garage_fan", "garage_vent", "garage_rackfans", "garage_ac", "garage_circuit", "garage_switch",
]
## Each goal sends one mail. The ids are those of the plan "Garage Pacing".
const GOAL_IDS: Array[String] = [
	"second_pc", "repairs_3", "quality_20", "day_20", "cool_4",
	"day_50", "fast_line", "circuit", "full_shelf", "quality_50", "day_200",
	"office", "first_rack", "first_contract", "first_hire", "team_run", "quality_60", "day_500", "day_1000", "day_2000",
	"hall", "first_server", "first_copies", "server_rack", "first_api", "day_3000", "servers_8", "more_power", "day_5000", "backup_power", "servers_32", "day_10000",
]
const LINE_MAX: int = 90
const TIP_COUNT: int = 16
const BOX_KEYS: Array[String] = ["joke_memory", "joke_registry", "joke_toolbar"]
const BOX_COUNT: int = 20
const EMPTY_KEYS: Array[String] = ["mail", "news", "inventory"]


func test_the_mail_has_each_key_and_no_other() -> void:
	var mail: Dictionary = _object("mail.json")
	var wanted: Array[String] = _story_keys()
	wanted.append_array(_goal_keys())
	wanted.append_array(MAIL_FIELDS.keys())
	for key: String in wanted:
		check(mail.has(key), "no mail %s" % key)
	for key: String in mail:
		check(key in wanted, "unknown mail %s" % key)


func test_each_story_mail_has_one_version_and_no_field() -> void:
	var mail: Dictionary = _object("mail.json")
	for key: String in _story_keys():
		var versions: Array = _list(mail.get(key))
		equal(versions.size(), 1, "versions of %s" % key)
		for version: Variant in versions:
			_check_mail(key, version, [])


## The story tells about the rental before the second PC. A player who does not know it finds
## nothing to buy for many weeks.
func test_an_early_mail_names_the_key_for_the_rental() -> void:
	var paper: JobPaper = JobPaper.new()
	var name: String = paper.rent_key.caption
	paper.free()
	var texts: PackedStringArray = PackedStringArray()
	for i: int in GameState.STORY_DAYS.size():
		if GameState.STORY_DAYS[i] <= 30:
			for version: Dictionary in _list(_object("mail.json").get("story_%02d" % (i + 1))):
				texts.append(str(version.get("body")))
	check("'%s'" % name in "\n".join(texts), "no early mail names the key '%s'" % name)


func test_each_goal_mail_has_one_version_and_no_field() -> void:
	var mail: Dictionary = _object("mail.json")
	for key: String in _goal_keys():
		var versions: Array = _list(mail.get(key))
		equal(versions.size(), 1, "versions of %s" % key)
		for version: Variant in versions:
			_check_mail(key, version, [])


func test_each_other_mail_has_enough_versions_and_only_its_fields() -> void:
	var mail: Dictionary = _object("mail.json")
	for key: String in MAIL_FIELDS:
		var versions: Array = _list(mail.get(key))
		var least: int = 1 if key in ONE_TIME else MAIL_VERSIONS
		check(versions.size() >= least, "%s has %d versions" % [key, versions.size()])
		for version: Variant in versions:
			_check_mail(key, version, MAIL_FIELDS[key])


func test_the_news_of_the_rivals_have_the_right_shape() -> void:
	var texts: Dictionary = _object("rivals.json")
	for kind: String in RIVAL_KINDS:
		check(not _list(texts.get(kind)).is_empty(), "no news %s" % kind)
	for key: String in texts:
		var parts: PackedStringArray = key.split("_", true, 1)
		check(parts[0] in RIVAL_KINDS and (parts.size() == 1 or RivalCatalog.standard().find(parts[1]) != null), "unknown news %s" % key)
		for one: Variant in _list(texts[key]):
			_text(one, "source", key)
			var headline: String = _text(one, "headline", key).format(RIVAL_FIELDS)
			var text: String = _text(one, "text", key).format(RIVAL_FIELDS)
			check(headline.length() <= HEADLINE_MAX, "%s: %d characters in: %s" % [key, headline.length(), headline])
			check(text.length() <= NEWS_TEXT_MAX, "%s: %d characters in: %s" % [key, text.length(), text])
			check(_fields(headline + text).is_empty(), "%s: an unknown field in: %s" % [key, headline])


func test_the_news_has_the_right_shape() -> void:
	var news: Array = _list(_data("news.json"))
	check(news.size() >= NEWS_COUNT, "the news has %d entries" % news.size())
	var ids: Array[String] = []
	for entry: Variant in news:
		if not entry is Dictionary:
			check(false, "a news entry is not an object")
			continue
		var id: String = _text(entry, "id", "news")
		check(not id in ids, "news id %s is used two times" % id)
		ids.append(id)
		var from: String = _text(entry, "from", id)
		check(_is_month(from), "%s: from %s is not a month such as 2020-01" % [id, from])
		var to: Variant = entry.get("to")
		check(to is String and (to == "" or _is_month(to)), "%s: to is not a month or empty" % id)
		if to is String and to != "" and _is_month(to) and _is_month(from):
			check(to >= from, "%s: to is before from" % id)
		_text(entry, "source", id)
		var headline: String = _text(entry, "headline", id)
		check(headline.length() <= HEADLINE_MAX, "%s: the headline has %d characters" % [id, headline.length()])
		var text: String = _text(entry, "text", id)
		check(text.length() <= NEWS_TEXT_MAX, "%s: the text has %d characters" % [id, text.length()])
		check(_fields(headline + text).is_empty(), "%s: a field in the news" % id)


func test_each_item_has_one_line() -> void:
	var items: Dictionary = _object("items.json")
	for id: String in ITEM_IDS:
		if not items.get(id) is Dictionary:
			check(false, "no item %s" % id)
			continue
		var line: String = _text(items[id], "line", id)
		check(line.length() <= LINE_MAX, "%s: the line has %d characters" % [id, line.length()])
	for id: String in items:
		check(id in ITEM_IDS, "unknown item %s" % id)


func test_the_system_has_its_tips_boxes_and_empty_texts() -> void:
	var os: Dictionary = _object("os.json")
	var tips: Array = _list(os.get("tips"))
	equal(tips.size(), TIP_COUNT, "tips")
	check(tips.all(_is_text), "a tip is not a text")
	var boxes: Variant = os.get("boxes")
	var count: int = 0
	if boxes is Dictionary:
		for key: String in boxes:
			check(key in BOX_KEYS, "unknown box key %s" % key)
		for key: String in BOX_KEYS:
			var list: Array = _list(boxes.get(key))
			check(not list.is_empty(), "%s has no box" % key)
			count += list.size()
			for box: Variant in list:
				_check_box(key, box)
	equal(count, BOX_COUNT, "boxes")
	var empty: Variant = os.get("empty")
	check(empty is Dictionary, "empty is not an object")
	if empty is Dictionary:
		for key: String in EMPTY_KEYS:
			_text(empty, key, "empty")


func _check_mail(key: String, version: Variant, allowed: Array) -> void:
	if not version is Dictionary:
		check(false, "%s: a version is not an object" % key)
		return
	_text(version, "from", key)
	var subject: String = _text(version, "subject", key)
	var body: String = _text(version, "body", key)
	check(subject.length() <= SUBJECT_MAX, "%s: %d characters in the subject: %s" % [key, subject.length(), subject])
	check(body.length() <= BODY_MAX, "%s: %d characters in the body of: %s" % [key, body.length(), subject])
	for field: String in _fields(str(version.get("from")) + subject + body):
		check(field in allowed, "%s: unknown field %s in: %s" % [key, field, subject])


func _check_box(key: String, box: Variant) -> void:
	if not box is Dictionary:
		check(false, "%s: a box is not an object" % key)
		return
	_text(box, "title", key)
	_text(box, "text", key)
	var buttons: Array = _list(box.get("buttons"))
	check(buttons.size() == 2 and buttons.all(_is_text), "%s: a box does not have two buttons" % key)


func _story_keys() -> Array[String]:
	var keys: Array[String] = []
	for i: int in STORY_COUNT:
		keys.append("story_%02d" % (i + 1))
	for choice: String in Story.CHOICES:
		for i: int in Story.LETTER_DAYS.size():
			keys.append("robin_%s_%d" % [choice, i + 1])
	return keys


func _goal_keys() -> Array[String]:
	var keys: Array[String] = []
	for id: String in GOAL_IDS:
		keys.append("goal_%s" % id)
	return keys


## The text of one key. A text that is absent or empty fails.
func _text(d: Dictionary, key: String, place: String) -> String:
	var value: Variant = d.get(key)
	check(_is_text(value), "%s: %s is absent or is not a text" % [place, key])
	return value if value is String else ""


func _is_text(value: Variant) -> bool:
	return value is String and value != ""


func _is_month(value: String) -> bool:
	var pattern: RegEx = RegEx.create_from_string("^\\d{4}-(0[1-9]|1[0-2])$")
	return pattern.search(value) != null


## Null when the file is absent or is not JSON.
func _data(file: String) -> Variant:
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(FOLDER + file)) != OK:
		check(false, "%s is not JSON" % file)
		return null
	return parser.data


func _object(file: String) -> Dictionary:
	var data: Variant = _data(file)
	check(data is Dictionary, "%s is not a JSON object" % file)
	return data if data is Dictionary else {}


func _list(value: Variant) -> Array:
	return value if value is Array else []


func _fields(text: String) -> Array[String]:
	var fields: Array[String] = []
	var pattern: RegEx = RegEx.create_from_string("\\{(\\w+)\\}")
	for found: RegExMatch in pattern.search_all(text):
		fields.append(found.get_string(1))
	return fields
