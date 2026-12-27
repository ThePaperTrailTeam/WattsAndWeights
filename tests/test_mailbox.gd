extends TestCase

const PAST: String = "2019-01-01"


func test_a_mail() -> void:
	var box: Mailbox = Mailbox.create(1)
	equal(box.mails().size(), 0, "empty")
	equal(box.unread(), 0, "nothing to read")
	box.add("item", {"item": "Brick"}, 5)
	box.add("breaker", {"watts": 3700, "limit": 3680}, 7)
	var mails: Array[Dictionary] = box.mails()
	equal(mails.map(func(m: Dictionary) -> String: return m["key"]), ["item", "breaker"], "order")
	equal(mails[1]["values"], {"watts": 3700, "limit": 3680}, "values")
	equal([mails[1]["hour"], mails[1]["is_read"]], [7, false], "the other fields")
	check(mails[0]["id"] != mails[1]["id"], "each mail has its own id")


func test_read_a_mail() -> void:
	var box: Mailbox = Mailbox.create(1)
	for i: int in 3:
		box.add("item", {}, i)
	box.read(box.mails()[1]["id"])
	box.read(box.mails()[1]["id"])
	box.read(999)
	equal(box.unread(), 2, "two are new")
	equal(box.mails().map(func(m: Dictionary) -> bool: return m["is_read"]),
			[false, true, false], "only this mail")


func test_it_keeps_60_mails() -> void:
	var box: Mailbox = Mailbox.create(1)
	for i: int in 70:
		box.add("item", {}, i)
	var mails: Array[Dictionary] = box.mails()
	equal(mails.size(), 60, "60 mails")
	equal([mails[0]["hour"], mails[-1]["hour"]], [10, 69], "the oldest mails are gone")


## The player pays for a place in each of these mails.
func test_it_never_removes_the_offer_of_a_place() -> void:
	var box: Mailbox = Mailbox.create(1)
	box.add("item", {}, 0)
	box.add(Mailbox.OFFICE_OFFER, {}, 1)
	for i: int in 30:
		box.add("item", {}, 2 + i)
	box.add(Mailbox.HALL_OFFER, {}, 32)
	for i: int in 100:
		box.add("item", {}, 33 + i)
	var mails: Array[Dictionary] = box.mails()
	equal(mails.size(), 60, "60 mails")
	equal([mails[0]["key"], mails[0]["hour"]], [Mailbox.OFFICE_OFFER, 1], "the first offer stays")
	equal([mails[1]["key"], mails[1]["hour"]], [Mailbox.HALL_OFFER, 32], "the second offer stays")
	equal([mails[2]["hour"], mails[-1]["hour"]], [75, 132], "the other old mails are gone")


func test_a_change_from_outside_does_not_change_a_mail() -> void:
	var box: Mailbox = Mailbox.create(1)
	var values: Dictionary = {"item": "Brick"}
	box.add("item", values, 0)
	values["item"] = "x"
	box.mails()[0]["values"]["item"] = "y"
	box.mails()[0]["is_read"] = true
	equal(box.mails()[0]["values"], {"item": "Brick"}, "values")
	equal(box.unread(), 1, "still new")


## The screen selects the text with this number.
func test_the_variant() -> void:
	var box: Mailbox = Mailbox.create(1)
	var other: Mailbox = Mailbox.create(1)
	var seen: Dictionary[int, bool] = {}
	for i: int in 50:
		box.add("item", {}, i)
		other.add("item", {}, i)
		var variant: int = box.mails()[-1]["variant"]
		check(variant >= 0 and variant <= 999, "variant %d" % variant)
		seen[variant] = true
	check(seen.size() > 30, "%d different numbers" % seen.size())
	equal(other.mails(), box.mails(), "the same seed gives the same numbers")


func test_a_mail_does_not_use_the_numbers_of_the_game() -> void:
	var s: GameState = _state()
	var before: int = s.rng.state
	s.mailbox.add("item", {}, 0)
	s.buy_item("wall")
	equal(s.rng.state, before, "the same state")


func test_the_story() -> void:
	var s: GameState = _state()
	equal(_keys(s), ["story_01"], "the first mail is there at the start")
	equal(s.mailbox.mails()[0]["hour"], 0, "its hour")
	var days: Array[int] = []
	while s.hour < 24 * 400:
		s.step_hour()
	for mail: Dictionary in s.mailbox.mails():
		if (mail["key"] as String).begins_with("story_"):
			days.append(mail["hour"] / 24 + 1)
			equal(mail["hour"] % 24, 0, "at midnight")
			equal(mail["key"], "story_%02d" % days.size(), "in order")
	equal(days, [1, 10, 25, 45, 70, 100, 130, 165, 200, 240, 290, 350] as Array[int], "days")


func test_a_mail_tells_of_a_new_graphics_card() -> void:
	var s: GameState = _state_with([
		TestParts.make("gpu", {"id": "a", "name": "Card A", "launch": "2020-01-03", "price": 300}),
		TestParts.make("gpu", {"id": "old", "launch": "2020-01-01"}),
		TestParts.make("cpu", {"id": "chip", "launch": "2020-01-02"}),
	])
	equal(_new_cards(s), [], "no mail for a card that is there at the start")
	_run_hours(s, 47)
	equal(_new_cards(s), [], "not one hour before the day, and not for a processor")
	_run_hours(s, 1)
	equal(_new_cards(s), [{"names": "Card A", "price": 300}], "on the first hour of the day")
	equal(s.mailbox.mails()[-1]["hour"], 48, "its hour")
	_run_hours(s, 48)
	equal(_new_cards(s).size(), 1, "one time only")


func test_one_mail_tells_of_all_cards_of_a_day() -> void:
	var cards: Array[Part] = []
	for i: int in 5:
		cards.append(TestParts.make("gpu", {
			"id": "card_%d" % i, "name": "Card %d" % i, "launch": "2020-01-02", "price": 500 - i,
		}))
	var s: GameState = _state_with(cards)
	_run_hours(s, 24)
	equal(_new_cards(s), [{"names": "Card 0, Card 1, Card 2, and 2 more", "price": 496}],
			"three names and the lowest price")
	s = _state_with(cards.slice(0, 2))
	_run_hours(s, 24)
	equal(_new_cards(s), [{"names": "Card 0, Card 1", "price": 499}], "two names")


func test_a_save_does_not_repeat_the_mail_of_a_card() -> void:
	var s: GameState = _state_with([TestParts.make("gpu", {"launch": "2020-01-02"})])
	_run_hours(s, 24)
	var loaded: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	_run_hours(loaded, 24)
	equal(_new_cards(loaded).size(), 1, "one mail")


func _state_with(parts: Array[Part]) -> GameState:
	var catalog: Catalog = Catalog.new()
	for part: Part in parts:
		catalog.add(part)
	return GameState.create(catalog, 1)


func _run_hours(s: GameState, hours: int) -> void:
	for i: int in hours:
		s.step_hour()


## The values of each mail about new graphics cards.
func _new_cards(s: GameState) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for mail: Dictionary in s.mailbox.mails():
		if mail["key"] == "new_card":
			found.append(mail["values"])
	return found


func test_the_power_company() -> void:
	var s: GameState = _state()
	_add(s)
	s.mailbox = Mailbox.create(1)
	_steps(s, 24 * 31 - 1)
	equal(_find(s, "power_bill").size(), 0, "not in January")
	s.step_hour()
	var watts: float = s.power_watts()
	var kwh: float = watts * 24.0 * 31.0 / 1000.0
	equal(_find(s, "power_bill").map(func(m: Dictionary) -> Dictionary: return m["values"]),
			[{"month": "January", "kwh": roundi(kwh), "amount": roundi(kwh * 0.15)}], "January")
	equal(s.date_text(), "1 February 2020", "the first day of the month")
	_add(s)
	_steps(s, 24 * 29)
	var bills: Array = _find(s, "power_bill")
	equal(bills.size(), 2, "one for each month")
	kwh = watts * 2.0 * 24.0 * 29.0 / 1000.0
	equal(bills[-1]["values"], {
		"month": "February", "kwh": roundi(kwh), "amount": roundi(kwh * 0.15),
	}, "only February")
	for value: Variant in bills[-1]["values"].values():
		check(value is String or value is int, "a word or a whole number")
	_steps(s, 24 * 307)
	equal(_find(s, "power_bill")[-1]["values"]["month"], "December", "a new year")


## The texts of the bills tell one story. After the last text, one of the last three comes.
func test_the_bills_come_in_the_order_of_their_story() -> void:
	var s: GameState = _state()
	var seen: Dictionary[int, bool] = {}
	var count: int = 0
	for day: int in 366 * 4:
		_steps(s, 24)
		if s.date_text().begins_with("1 "):
			var variant: int = _find(s, "power_bill")[-1]["variant"]
			if count < 9:
				equal(variant, count, "bill %d" % (count + 1))
			else:
				check(variant >= 6 and variant <= 8, "bill %d: %d" % [count + 1, variant])
				seen[variant] = true
			count += 1
	equal(count, 48, "four years")
	equal(seen.size(), 3, "each of the last three")


func test_a_load_does_not_start_the_story_of_the_bills_again() -> void:
	var s: GameState = _state()
	_steps(s, 24 * 61)
	var data: Dictionary = s.to_dict()
	# A save from before this value has the bills in its mailbox only.
	var old: Dictionary = data.duplicate(true)
	old.erase("bills")
	for d: Dictionary in [data, old]:
		var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog)
		if again == null:
			check(false, "the data must load")
			return
		equal(again.to_dict(), data, "the same state")
		_steps(again, 24 * 31)
		equal(_find(again, "power_bill").map(func(m: Dictionary) -> int: return m["variant"]),
				[0, 1, 2], "the next bill")


func test_a_mail_with_its_own_variant() -> void:
	var box: Mailbox = Mailbox.create(1)
	var other: Mailbox = Mailbox.create(1)
	box.add("power_bill", {}, 0, 0)
	equal(box.mails()[0]["variant"], 0, "the variant")
	box.add("item", {}, 0)
	other.add("item", {}, 0)
	equal(box.mails()[1]["variant"], other.mails()[0]["variant"], "it uses no random number")


## The bank writes when the event comes, and not again each hour.
func test_the_bank() -> void:
	var s: GameState = _state()
	_add(s)
	s.cash = 0.001
	_steps(s, 48)
	var mails: Array = _find(s, "cash_low")
	equal(mails.size(), 1, "one mail")
	equal(mails[0]["values"], {"cash": -1}, "a whole number")
	equal(mails[0]["hour"], 1, "at once")


func test_the_first_dollar() -> void:
	var s: GameState = _state()
	var model: AiModel = AiModel.new()
	model.id = 1000
	model.name = "Parrot"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 30.0
	s.models.append(model)
	s.release(1000)
	s.serve(_add(s).id)
	_steps(s, 24 * 9)
	equal(_find(s, "first_dollar").map(func(m: Dictionary) -> Dictionary: return m["values"]),
			[{"name": "Parrot"}], "one mail with the name")


## The mail is there before the event, so a listener sees it.
func test_a_trip() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s, "strong")
	s.start_training(m.id, "Tiny", 0.1, 20.0)
	var seen: Array[Dictionary] = []
	var box: Mailbox = s.mailbox
	s.happened.connect(func(event: Dictionary) -> void:
		if event["type"] == "record":
			return
		equal(box.mails()[-1]["values"], {"watts": event["watts"], "limit": event["limit"]},
				"the values of the event")
		seen.append(event))
	s.step_hour()
	equal(seen.size(), 1, "one event")
	equal(_find(s, "breaker").size(), 1, "one mail")


func test_an_item() -> void:
	var s: GameState = _state()
	var events: Array[Dictionary] = []
	s.happened.connect(func(event: Dictionary) -> void: events.append(event))
	s.buy_item("wall")
	s.buy_item("wall")
	equal(_find(s, "item").map(func(m: Dictionary) -> Dictionary: return m["values"]),
			[{"item": "Big Wall"}], "one mail with the name")
	equal(events.size(), 0, "no event card")


func test_mail_is_in_the_save_data() -> void:
	var s: GameState = _state()
	s.buy_item("wall")
	s.mailbox.read(s.mailbox.mails()[0]["id"])
	_steps(s, 24 * 30)
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	if again == null:
		check(false, "the data must load")
		return
	equal(again.to_dict(), s.to_dict(), "equal")
	equal(again.mailbox.mails(), s.mailbox.mails(), "the same mails")
	equal(again.mailbox.unread(), s.mailbox.unread(), "the same number of new mails")
	_steps(s, 24 * 60)
	_steps(again, 24 * 60)
	equal(again.mailbox.mails(), s.mailbox.mails(), "the same mails later")


func _state() -> GameState:
	var c: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		c.add(TestParts.make(type, {"launch": PAST}))
	c.add(TestParts.make("gpu", {"id": "strong", "launch": PAST, "watts": 4000}))
	c.add(TestParts.make("psu", {"id": "large", "launch": PAST, "capacity_w": 9000}))
	return GameState.create(c, 7, ItemCatalog.from_text(
			'[{"id":"wall","kind":"wallpaper","name":"Big Wall","price":5}]'))


func _steps(s: GameState, count: int) -> void:
	for i: int in count:
		s.step_hour()


func _keys(s: GameState) -> Array:
	return s.mailbox.mails().map(func(m: Dictionary) -> String: return m["key"])


func _find(s: GameState, key: String) -> Array:
	return s.mailbox.mails().filter(func(m: Dictionary) -> bool: return m["key"] == key)


func _add(s: GameState, card: String = "gpu") -> Machine:
	var b: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		var id: String = type
		if card == "strong":
			id = {"gpu": "strong", "psu": "large"}.get(type, type)
		s.inventory.append(id)
		b.place(s.catalog.find(id))
	equal(s.assemble(b, "Rig"), "", "assemble")
	return s.machines.back()
