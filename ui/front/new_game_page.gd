class_name NewGamePage
extends RefCounted
## The lines of the page for a new game: the kind of the game, and then the choices of this kind.
## The values stay in the dictionary of the page, so the page can build itself again.

const CHALLENGE_FILE: String = "res://data/text/challenges.json"
const KIND_TEXTS: PackedStringArray = ["The story", "Free game", "Challenge"]
const WORLD_TEXTS: PackedStringArray = ["Kind", "Fair", "Unkind"]
const PLACE_TEXTS: PackedStringArray = ["Garage", "Garage, office", "All three"]
const ABOUT: Dictionary[String, String] = {
	GameSetup.CAMPAIGN: "One garage in January 2020, $850, and a letter from Robin.",
	GameSetup.SANDBOX: "Your year, your money, your rooms. No letters from Robin, and no records.",
}
const LINES: Array[String] = ["kind", "difficulty", "challenge", "year", "cash", "place", "has_faults"]

## The words of each challenge: `name` and `about`.
static var _challenges: Dictionary = {}


static func challenge_text(id: String, part: String) -> String:
	if _challenges.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHALLENGE_FILE))
		if read is Dictionary:
			_challenges = read
	return str((_challenges.get(id, {}) as Dictionary).get(part, id))


## The goal of a challenge in one line, such as `Profit of $150 a day before 1 March 2021.`
static func goal_text(id: String) -> String:
	var rule: Dictionary = HouseRules.CHALLENGES[id]
	var last: int = (int(rule["start"]) + int(rule["days"])) * 24
	return "Goal: a profit of %s a day before %s." % ["$" + Money.count(roundi(rule["profit"])), ReaderApp.date_of(last)]


static func build(page: ClipPage, values: Dictionary) -> void:
	var setup: GameSetup = setup_of(values)
	page.value("kind", "Game", GameSetup.KINDS, KIND_TEXTS, setup.kind)
	if setup.kind == GameSetup.CHALLENGE:
		var ids: Array[String] = HouseRules.CHALLENGES.keys()
		var names: PackedStringArray = PackedStringArray()
		for id: String in ids:
			names.append(challenge_text(id, "name"))
		page.value("challenge", "Challenge", ids, names, setup.challenge)
		page.text(challenge_text(setup.challenge, "about"), true)
		page.text(goal_text(setup.challenge), true)
		return
	page.value("difficulty", "World", GameSetup.DIFFICULTIES, WORLD_TEXTS, setup.difficulty)
	if setup.kind == GameSetup.SANDBOX:
		var years: Array[int] = []
		var year_texts: PackedStringArray = PackedStringArray()
		for year: int in range(GameSetup.FIRST_YEAR, GameSetup.LAST_YEAR + 1):
			years.append(year)
			year_texts.append(str(year))
		var cash_texts: PackedStringArray = PackedStringArray()
		for cash: float in GameSetup.CASH:
			cash_texts.append("$" + Money.count(roundi(cash)))
		page.value("year", "Year", years, year_texts, setup.year)
		page.value("cash", "Cash", GameSetup.CASH, cash_texts, setup.cash)
		page.value("place", "Rooms", GameSetup.PLACES, PLACE_TEXTS, setup.place)
		page.tick("has_faults", "Parts can die", setup.has_faults)
	page.text(ABOUT[setup.kind], true)


## The selection of the page. A value that nobody selected has its first value.
static func setup_of(values: Dictionary) -> GameSetup:
	var setup: GameSetup = GameSetup.new()
	for line: String in LINES:
		if values.has(line):
			setup.set(line, values[line])
	if setup.kind == GameSetup.CHALLENGE and setup.challenge.is_empty():
		setup.challenge = HouseRules.CHALLENGES.keys()[0]
	return setup


## The usual name of a new game in a slot.
static func name_of(setup: GameSetup, number: int) -> String:
	match setup.kind:
		GameSetup.CHALLENGE:
			return challenge_text(setup.challenge, "name")
		GameSetup.SANDBOX:
			return "Free game %d" % number
	return "Garage %d" % number
