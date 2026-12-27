extends TestCase
## Tests of the way to the hall: the offer, the payment, and the goals after it.

const TYPES: Array[String] = PcBuild.SLOTS

var _events: Array[Dictionary] = []


func test_the_offer_comes_on_the_morning_after_the_last_goal_of_the_office() -> void:
	var s: GameState = _state()
	s.open_office()
	_run_to(s, 9)
	check(not s.is_hall_offered, "no offer without the goal")
	s.goals_done.append("day_2000")
	_run_to(s, 7)
	check(not s.is_hall_offered, "not before 08:00")
	_run_to(s, 8)
	check(s.is_hall_offered, "at 08:00")
	equal(_mails(s, Mailbox.HALL_OFFER), 1, "one mail")
	equal(_events.filter(_is_offer).size(), 1, "one event")
	for i: int in 48:
		s.step_hour()
	equal(_mails(s, Mailbox.HALL_OFFER), 1, "it comes one time")


func test_a_company_with_no_office_gets_no_offer_of_a_hall() -> void:
	var s: GameState = _state()
	s.goals_done.append("day_2000")
	_run_to(s, 8)
	check(not s.is_hall_offered, "the office is first")


func test_the_offer_is_in_the_save() -> void:
	var s: GameState = _state()
	s.open_office()
	s.is_hall_offered = true
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(again != null and again.is_hall_offered, "after the load")


func test_the_payment_opens_the_hall_one_time() -> void:
	var s: GameState = _state()
	s.open_office()
	s.cash = SiteKind.HALL_MOVE_PRICE * 3.0
	check(not s.rent_hall().is_empty(), "nobody offers a hall")
	s.is_hall_offered = true
	s.cash = SiteKind.HALL_MOVE_PRICE - 1.0
	check(s.rent_hall().contains("$60,000"), "not enough money: " + s.rent_hall())
	check(not s.has_hall(), "no hall")
	equal(s.cash, SiteKind.HALL_MOVE_PRICE - 1.0, "it takes nothing")
	s.cash = SiteKind.HALL_MOVE_PRICE * 3.0
	equal(s.rent_hall(), "", "the payment")
	check(s.has_hall() and s.has_office(), "both are there")
	near(s.cash, SiteKind.HALL_MOVE_PRICE * 2.0, 0.001, "the price")
	equal(s.find_site(Site.HALL).racks.size(), 1, "the first rack")
	equal(_mails(s, "hall_open"), 1, "the mail with the key")
	check(not s.rent_hall().is_empty(), "not a second time")
	near(s.cash, SiteKind.HALL_MOVE_PRICE * 2.0, 0.001, "it takes nothing again")


func test_the_other_places_do_not_change() -> void:
	var s: GameState = _state()
	s.open_office()
	s.is_hall_offered = true
	s.cash = SiteKind.HALL_MOVE_PRICE
	var before: Dictionary = s.to_dict()
	equal(s.rent_hall(), "", "the payment")
	var after: Dictionary = s.to_dict()
	equal([after["machines"], after["sites"].slice(0, 1)], [before["machines"], before["sites"]], "the places")


func test_the_mail_of_the_offer_pays_for_the_hall() -> void:
	var s: GameState = _state()
	s.open_office()
	s.goals_done.append("day_2000")
	_run_to(s, 8)
	var app: MailApp = MailApp.new()
	app.bind(s)
	check(not app.rent_button.visible and not app.rent_terms.visible, "no key before the mail shows")
	s.cash = 10.0
	app.show_entry(_id(s, Mailbox.HALL_OFFER))
	check(app.rent_button.visible and app.rent_button.disabled, "no money")
	check(app.rent_reason.visible and app.rent_reason.text.contains("$60,000"), "the reason: " + app.rent_reason.text)
	for word: String in ["8 racks", "4 servers", "50,000 W", "first rack",
			"rent is $%s each day" % UiKit.count(roundi(SiteKind.HALL_RENT_PER_DAY)), "each rack adds $%s." % UiKit.count(roundi(SiteKind.HALL_RACK_RENT_PER_DAY)),
			"with all 8"]:
		check(app.rent_terms.text.contains(word), "%s in: %s" % [word, app.rent_terms.text])
	s.cash = SiteKind.HALL_MOVE_PRICE
	app.refresh()
	check(not app.rent_button.disabled and not app.rent_reason.visible, "enough money")
	check(app.rent_button.text.contains("hall for $60,000"), app.rent_button.text)
	var count: Array[int] = [0, 0]
	app.hall_rented.connect(func() -> void: count[0] += 1)
	app.office_rented.connect(func() -> void: count[1] += 1)
	app.rent_button.pressed.emit()
	check(s.has_hall(), "the hall")
	equal(count, [1, 0] as Array[int], "the signals")
	check(not app.rent_button.visible and not app.rent_terms.visible, "the key is gone")
	app.free()


func test_the_goals_of_the_hall_come_after_the_offer() -> void:
	var s: GameState = _state()
	s.is_office_offered = true
	s.goals_done = Goals.LIST + Goals.OFFICE
	equal(s.goal(), "", "no goal before the offer")
	s.is_hall_offered = true
	equal(s.goal(), "hall", "the hall")
	s.open_office()
	s.cash = SiteKind.HALL_MOVE_PRICE
	equal(s.rent_hall(), "", "the payment")
	equal(s.goal(), "first_server", "the next goal")
	equal(_mails(s, "goal_hall"), 1, "one mail")
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(again != null and again.goals_done.has("hall"), "the goal is in the save")


## A PC with a rack case can stand in the hall, but it is no server.
func test_the_goals_count_only_servers() -> void:
	var s: GameState = _state()
	s.open_office()
	s.open_hall()
	s.find_site(Site.HALL).racks.append(Site.Rack.new())
	_add(s, "case_rack")
	equal(Goals.progress("first_server", s), Vector2(0, 1), "a PC in a rack case")
	for index: int in 7:
		_add(s, "case_server")
	check(Goals.is_done("first_server", s) and Goals.is_done("server_rack", s), "the first rack")
	equal(Goals.progress("servers_8", s), Vector2(7, 8), "seven servers")
	equal(s.sell_machine(s.machines[0].id), "", "sell")
	_add(s, "case_server")
	check(Goals.is_done("servers_8", s), "eight servers")


func test_the_goals_of_the_profit() -> void:
	for amount: float in [3000.0, 5000.0, 10000.0]:
		var id: String = "day_%d" % roundi(amount)
		check(Goals.HALL.has(id), "%s is a goal of the hall" % id)
		var s: GameState = _state()
		s.hour = 9 * 24
		for day: int in 7:
			s.ledger.add(2 + day, "income", amount - 1.0)
		check(not Goals.is_done(id, s), "%s: too little" % id)
		s.ledger.add(8, "income", 7.0)
		check(Goals.is_done(id, s), "%s: enough" % id)


# ---------------------------------------------------------------- helpers

func _add(s: GameState, case_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		var id: String = case_id if type == "case" else type
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC", Site.HALL), "", "a PC")


func _is_offer(event: Dictionary) -> bool:
	return event["type"] == "hall_offer"


func _mails(s: GameState, key: String) -> int:
	return s.mailbox.mails().filter(func(mail: Dictionary) -> bool: return mail["key"] == key).size()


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


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in TYPES:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.server_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new())
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s
