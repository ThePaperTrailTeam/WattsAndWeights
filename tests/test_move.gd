extends TestCase
## Tests of the way to the office: the offer and the payment.

const TYPES: Array[String] = PcBuild.SLOTS

var _events: Array[Dictionary] = []


func test_the_offer_comes_on_the_morning_after_the_last_goal() -> void:
	var s: GameState = _state()
	_run_to(s, 9)
	check(not s.is_office_offered, "no offer without the goal")
	s.goals_done.append("day_200")
	_run_to(s, 7)
	check(not s.is_office_offered, "not before 08:00")
	_run_to(s, 8)
	check(s.is_office_offered, "at 08:00")
	equal(_offers(s), 1, "one mail")
	equal(_events.filter(_is_offer).size(), 1, "one event")
	for i: int in 48:
		s.step_hour()
	equal(_offers(s), 1, "it comes one time")


func test_the_move_takes_the_money_one_time() -> void:
	var s: GameState = _state()
	s.cash = Site.MOVE_PRICE * 3.0
	check(not s.rent_office().is_empty(), "nobody offers an office")
	check(not s.has_office(), "no office")
	s.is_office_offered = true
	s.cash = Site.MOVE_PRICE - 1.0
	check(not s.rent_office().is_empty(), "not enough money")
	equal(s.cash, Site.MOVE_PRICE - 1.0, "it takes nothing")
	s.cash = Site.MOVE_PRICE * 3.0
	equal(s.rent_office(), "", "the move")
	check(s.has_office(), "the office is there")
	near(s.cash, Site.MOVE_PRICE * 2.0, 0.001, "the price")
	check(not _id(s, "office_open").is_empty(), "the mail with the key")
	check(not s.rent_office().is_empty(), "not a second time")
	near(s.cash, Site.MOVE_PRICE * 2.0, 0.001, "it takes nothing again")


func test_the_pcs_of_the_garage_stay_there() -> void:
	var s: GameState = _offered()
	_add(s, Site.GARAGE)
	equal(s.rent_office(), "", "the move")
	equal(s.machines_in(Site.GARAGE).size(), 1, "in the garage")
	equal(s.machines_in(Site.OFFICE).size(), 0, "not in the office")


func test_the_offer_is_in_the_save() -> void:
	var s: GameState = _offered()
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(again != null and again.is_office_offered, "after the load")
	var d: Dictionary = s.to_dict()
	d["office_offered"] = "yes"
	equal(GameState.from_dict(d, s.catalog, s.item_catalog), null, "a wrong value")


# ---------------------------------------------------------------- helpers

func _is_offer(event: Dictionary) -> bool:
	return event["type"] == "office_offer"


func _offers(s: GameState) -> int:
	return s.mailbox.mails().filter(
			func(mail: Dictionary) -> bool: return mail["key"] == Mailbox.KEPT).size()


func _id(s: GameState, key: String) -> String:
	for mail: Dictionary in s.mailbox.mails():
		if mail["key"] == key:
			return str(mail["id"])
	return ""


## At least one hour, and then to this hour of the day.
func _run_to(s: GameState, hour: int) -> void:
	s.step_hour()
	while s.hour % 24 != hour:
		s.step_hour()


func _offered() -> GameState:
	var s: GameState = _state()
	s.is_office_offered = true
	s.cash = Site.MOVE_PRICE * 2.0
	return s


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in TYPES:
		parts.add(TestParts.make(type))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new())
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


func _add(s: GameState, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		s.inventory.append(type)
		build.place(s.catalog.find(type))
	equal(s.assemble(build, "PC", site_id), "", "a PC in the %s" % site_id)
